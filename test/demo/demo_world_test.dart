import 'dart:io';

import 'package:arkada/core/auth/auth_service.dart';
import 'package:arkada/core/auth/mock_auth_service.dart';
import 'package:arkada/core/geo/geo.dart';
import 'package:arkada/data/models/friendship.dart';
import 'package:arkada/data/models/meetup.dart';
import 'package:arkada/data/models/user_status.dart';
import 'package:arkada/data/repositories/friend_repository.dart';
import 'package:arkada/data/repositories/direct_chat_repository.dart';
import 'package:arkada/data/repositories/meetup_repository.dart';
import 'package:arkada/data/repositories/poke_repository.dart';
import 'package:arkada/data/repositories/status_repository.dart';
import 'package:arkada/demo/demo_world.dart';
import 'package:arkada/demo/seed_data.dart';
import 'package:fake_cloud_firestore/fake_cloud_firestore.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  final seed = SeedData.parse(File('assets/seed/seed_data.json').readAsStringSync());

  test('seed dosyası tutarlı', () {
    final uids = seed.users.map((u) => u.uid).toSet();
    expect(uids, contains(seed.meUid));
    for (final (a, b) in [...seed.friendships, ...seed.requests, ...seed.hidden]) {
      expect(uids, containsAll([a, b]));
    }
  });

  test('hareket desenleri: daire ve ileri-geri çizgi', () {
    final circle = Movement(type: 'circle', radiusM: 100, periodS: 100);
    final p0 = circle.positionAt(seed.center, 0);
    final pHalf = circle.positionAt(seed.center, 50);
    expect(haversineMeters(p0, pHalf), closeTo(200, 2));
    expect(circle.at(0).speed, closeTo(2 * 3.14159 * 100 / 100, 0.01));

    final line = Movement(type: 'line', from: (0, 0), to: (1000, 0), periodS: 100);
    expect(line.at(50).east, closeTo(1000, 0.001));
    expect(line.at(100).east, closeTo(0, 0.001));
    expect(line.at(25).east, closeTo(500, 0.001));
  });

  test('seed yazılır: arkadaşlık, gizli paylaşım, hayalet, istek, buluşma', () async {
    final db = FakeFirebaseFirestore();
    final world = DemoWorld(db, seed);
    await world.writeSeed();

    final friends = await FriendRepository(db).watchFriends(seed.meUid).first;
    expect(friends.length, 6);
    // Selin konumunu demo kullanıcısından gizliyor.
    final selinSide = await db.doc('users/u_selin/friends/u_demo').get();
    expect(selinSide.data()!['shareLocation'], isFalse);
    // Hayalet Elif'in konumu yok, diğer botların var.
    expect((await db.doc('locations/u_elif').get()).exists, isFalse);
    expect((await db.doc('locations/u_ayse').get()).exists, isTrue);
    // Demo kullanıcısının konumunu bot üretmez.
    expect((await db.doc('locations/u_demo').get()).exists, isFalse);
    expect((await db.doc('friendRequests/u_deniz_u_demo').get()).exists, isTrue);
    expect((await db.doc('meetups/m_kahve').get()).exists, isTrue);
  });

  test('bot gelen isteği kabul eder', () async {
    final db = FakeFirebaseFirestore();
    final world = DemoWorld(db, seed, tick: const Duration(hours: 1));
    await world.writeSeed();
    world.start();
    await FriendRepository(db)
        .sendRequest(from: seed.meUid, to: 'u_burak', fromName: 'Demo');
    await Future<void>.delayed(const Duration(seconds: 5));
    expect((await db.doc('users/u_demo/friends/u_burak').get()).exists, isTrue);
    expect((await db.doc('friendRequests/${FriendRequest.idFor('u_demo', 'u_burak')}').get())
        .exists, isFalse);
    world.dispose();
  }, timeout: const Timeout(Duration(seconds: 20)));

  test('demo kullanıcısı "Müsaitim" derse bir arkadaşı "Geliyorum" der (D65)', () async {
    final db = FakeFirebaseFirestore();
    final world = DemoWorld(db, seed,
        tick: const Duration(hours: 1), replyDelay: const Duration(milliseconds: 100));
    await world.writeSeed();
    world.start();
    final statuses = StatusRepository(db);
    // Başka bir durum yanıtlanmaz.
    await statuses.set(seed.meUid, emoji: '📖', preset: StatusPreset.reading, hours: 1);
    await Future<void>.delayed(const Duration(milliseconds: 300));
    expect((await db.collection('statuses/${seed.meUid}/replies').get()).docs, isEmpty);

    await statuses.set(seed.meUid, emoji: '🙋', preset: StatusPreset.available, hours: 1);
    await Future<void>.delayed(const Duration(milliseconds: 300));
    final replies = await statuses.watchReplies(seed.meUid).first;
    expect(replies.map((r) => r.from), ['u_ayse']);
    final status = UserStatus.fromMap(
        seed.meUid, (await db.doc('statuses/${seed.meUid}').get()).data()!);
    expect(replies.single.answers(status), isTrue);

    // Yanıt gelmeden durum kalkarsa bot yanıtlamaz.
    await statuses.clear(seed.meUid);
    await statuses.set(seed.meUid, emoji: '🙋', preset: StatusPreset.available, hours: 1);
    await statuses.clear(seed.meUid);
    await Future<void>.delayed(const Duration(milliseconds: 300));
    expect((await db.collection('statuses/${seed.meUid}/replies').get()).docs, isEmpty);

    // Durumu Ayşe'den gizleyince (D136) o da yanıtlamaz.
    await db.doc('users/${seed.meUid}/friends/u_ayse').update({'noStatus': true});
    await statuses.set(seed.meUid, emoji: '🙋', preset: StatusPreset.available, hours: 2);
    await Future<void>.delayed(const Duration(milliseconds: 300));
    expect((await db.collection('statuses/${seed.meUid}/replies').get()).docs, isEmpty);
    world.dispose();
  });

  test('yarış modunda botlar noktaya "sürer", yolda ETA yayınlar, varınca varışı yazar (D67)',
      () async {
    final db = FakeFirebaseFirestore();
    // Mehmet 1,1 sn'de, Ayşe 1,3 sn'de varır (uid'e göre sabit).
    final world = DemoWorld(db, seed,
        tick: const Duration(milliseconds: 50),
        acceptDelay: Duration.zero,
        raceTime: const Duration(milliseconds: 500));
    await world.writeSeed();
    final point = offsetMeters(seed.center, 600, 400);
    final id = await MeetupRepository(db).create(
      ownerId: seed.meUid,
      ownerName: 'Demo',
      title: 'Yarış',
      point: point,
      inviteeUids: ['u_ayse', 'u_mehmet'],
      duration: const Duration(hours: 1),
      race: true,
    );
    world.start();
    await Future<void>.delayed(const Duration(milliseconds: 500));
    var m = Meetup.fromDoc(await db.doc('meetups/$id').get());
    expect(m.acceptedUids, containsAll(['u_ayse', 'u_mehmet']));
    expect(m.arrivals, isEmpty);
    final midway = m.progress['u_ayse']!;
    expect(midway.distanceM, greaterThan(0));
    expect(midway.etaS, greaterThan(0));

    await Future<void>.delayed(const Duration(milliseconds: 1500));
    m = Meetup.fromDoc(await db.doc('meetups/$id').get());
    expect(m.arrivals.keys, containsAll(['u_ayse', 'u_mehmet']));
    expect(m.arrivals['u_mehmet']!.isBefore(m.arrivals['u_ayse']!), isTrue);
    expect(m.standings(DateTime.now()).first.uid, 'u_mehmet');
    // Haritada da noktadalar.
    final loc = (await db.doc('locations/u_ayse').get()).data()!;
    expect(haversineMeters(GeoPoint(loc['lat'] as double, loc['lng'] as double), point),
        lessThan(5));

    // Buluşma bitince her zamanki hareketlerine dönerler.
    await MeetupRepository(db).end(id);
    await Future<void>.delayed(const Duration(milliseconds: 200));
    final after = (await db.doc('locations/u_ayse').get()).data()!;
    expect(haversineMeters(GeoPoint(after['lat'] as double, after['lng'] as double), point),
        greaterThan(50));
    world.dispose();
  });

  test('bot birebir mesaja yanıt yazar, dürtene karşılık verir; tohum sohbeti yanıtlanmaz (D150)',
      () async {
    final db = FakeFirebaseFirestore();
    final world = DemoWorld(db, seed,
        tick: const Duration(hours: 1), chatReplyDelay: const Duration(milliseconds: 100));
    await world.writeSeed();
    world.start();
    await Future<void>.delayed(const Duration(milliseconds: 300));
    final chats = DirectChatRepository(db);
    Future<List<String>> fromAyse() async => [
          for (final m in await chats.watch(seed.meUid, 'u_ayse').first)
            if (m.from == 'u_ayse') m.text,
        ];
    final before = await fromAyse();
    expect(before, hasLength(1), reason: 'tohumdaki tek mesaj; yeni yanıt yok');

    await chats.send(me: seed.meUid, peer: 'u_ayse', name: 'Demo', text: 'Selam!');
    await Future<void>.delayed(const Duration(milliseconds: 400));
    final after = await fromAyse();
    expect(after, hasLength(2));
    expect(DemoWorld.chatReplies, contains(after.last));
    final thread = await db.doc('users/${seed.meUid}/threads/u_ayse').get();
    expect(thread.data()!['from'], 'u_ayse', reason: 'okunmamış rozeti ve bildirim için');

    await PokeRepository(db).send(from: seed.meUid, to: 'u_mehmet', emoji: '🔥');
    await Future<void>.delayed(const Duration(milliseconds: 400));
    final back = await db.doc('users/${seed.meUid}/pokes/u_mehmet').get();
    expect(back.data()?['emoji'], '🔥');
    world.dispose();
  });

  test('chatty kapalıyken (uçtan uca testler) bot yanıt vermez', () async {
    final db = FakeFirebaseFirestore();
    final world = DemoWorld(db, seed,
        tick: const Duration(hours: 1),
        chatReplyDelay: const Duration(milliseconds: 50),
        chatty: false);
    await world.writeSeed();
    world.start();
    await PokeRepository(db).send(from: seed.meUid, to: 'u_mehmet', emoji: '🔥');
    await Future<void>.delayed(const Duration(milliseconds: 300));
    expect((await db.doc('users/${seed.meUid}/pokes/u_mehmet').get()).exists, isFalse);
    world.dispose();
  });

  test('uzak konumda sahte arkadaşlar kullanıcının yanına taşınır', () async {
    final db = FakeFirebaseFirestore();
    final world = DemoWorld(db, seed);
    await world.writeSeed();
    const ankara = GeoPoint(39.9334, 32.8597);
    await world.recenterIfFar(ankara);
    final d = await db.doc('locations/u_zeynep').get();
    final p = GeoPoint(d.data()!['lat'] as double, d.data()!['lng'] as double);
    expect(haversineMeters(p, ankara), lessThan(3000));
  });

  test('mock auth: seed hesabı, e-posta bağlantısı, telefon kodu', () async {
    final auth = MockAuthService();
    DemoWorld(FakeFirebaseFirestore(), seed).registerAccounts(auth);
    final u = await auth.signInWithEmail('ayse@arkada.app', seed.password);
    expect(u.uid, 'u_ayse');
    await expectLater(auth.signInWithEmail('ayse@arkada.app', 'yanlis'), throwsA(anything));

    // Şifresiz: bağlantıyla yeni hesap (D47).
    await auth.sendSignInLink('Yeni@X.com');
    final link = (await auth.demoInbox('yeni@x.com'))!;
    expect(auth.isSignInLink(link), isTrue);
    await expectLater(
      auth.signInWithLink('baska@x.com', link),
      throwsA(isA<AuthFailure>().having((e) => e.code, 'code', 'link-email-mismatch')),
    );
    final n = await auth.signInWithLink('yeni@x.com', link);
    expect(n.uid, startsWith('local-'));
    expect(n.emailVerified, isTrue);
    // Bağlantı tek kullanımlık.
    await expectLater(
      auth.signInWithLink('yeni@x.com', link),
      throwsA(isA<AuthFailure>().having((e) => e.code, 'code', 'link-invalid')),
    );
    // Aynı adrese yeni bağlantı → aynı hesap.
    await auth.sendSignInLink('yeni@x.com');
    final again = await auth.signInWithLink('yeni@x.com', (await auth.demoInbox('yeni@x.com'))!);
    expect(again.uid, n.uid);
    // Şifresiz hesap şifreyle açılamaz.
    await expectLater(auth.signInWithEmail('yeni@x.com', ''), throwsA(anything));

    final v = await auth.startPhoneSignIn('+905550000002');
    await expectLater(v.confirm('000000'), throwsA(anything));
    expect((await v.confirm(MockAuthService.demoSmsCode)).uid, 'u_mehmet');
  });
}
