import 'package:arkada/core/auth/auth_service.dart';
import 'package:arkada/core/geo/geo.dart';
import 'package:arkada/data/models/app_user.dart';
import 'package:arkada/data/models/contact_lookup.dart';
import 'package:arkada/data/models/friendship.dart';
import 'package:arkada/data/models/meetup.dart';
import 'package:arkada/data/models/user_location.dart';
import 'package:arkada/data/models/user_status.dart';
import 'package:arkada/data/repositories/account_repository.dart';
import 'package:arkada/data/repositories/chat_repository.dart';
import 'package:arkada/data/repositories/consent_repository.dart';
import 'package:arkada/data/repositories/direct_chat_repository.dart';
import 'package:arkada/data/repositories/friend_repository.dart';
import 'package:arkada/data/repositories/location_repository.dart';
import 'package:arkada/data/repositories/meetup_repository.dart';
import 'package:arkada/data/repositories/poke_repository.dart';
import 'package:arkada/data/repositories/safety_repository.dart';
import 'package:arkada/data/repositories/status_repository.dart';
import 'package:arkada/data/repositories/user_repository.dart';
import 'package:cloud_firestore/cloud_firestore.dart' show Timestamp;
import 'package:fake_cloud_firestore/fake_cloud_firestore.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  late FakeFirebaseFirestore db;
  late FriendRepository friends;
  late UserRepository users;

  setUp(() async {
    db = FakeFirebaseFirestore();
    friends = FriendRepository(db);
    users = UserRepository(db);
    await users.saveProfile(const AppUser(uid: 'a', displayName: 'Ali'));
    await users.saveProfile(const AppUser(uid: 'b', displayName: 'Banu'));
    await users.ensureLookups(const AuthUser(
        uid: 'a', email: 'Ali@X.com', phone: '+905551112233', emailVerified: true));
    await users.ensureLookups(
        const AuthUser(uid: 'b', email: 'banu@x.com', emailVerified: true));
  });

  test('telefon normalizasyonu', () {
    expect(normalizePhone('0555 111 22 33'), '+905551112233');
    expect(normalizePhone('5551112233'), '+905551112233');
    expect(normalizePhone('+90 (555) 111-22-33'), '+905551112233');
    expect(normalizePhone('0049 170 1234567'), '+491701234567');
  });

  test('e-posta (büyük/küçük harf duyarsız) ve telefonla arama', () async {
    expect((await users.search('ALI@x.com')).single.uid, 'a');
    expect((await users.search(' ali@x.com ')).single.uid, 'a');
    expect((await users.search('+90 555 111 2233')).single.uid, 'a');
    expect((await users.search('0555 111 22 33')).single.uid, 'a');
    expect(await users.search('yok@x.com'), isEmpty);
    expect(await users.search('12'), isEmpty);
  });

  test('arama anahtarları kurallarla aynı: sha256, küçük harf hex (D37)', () {
    // firebase/test ve firestore.rules aynı değerleri üretir.
    expect(emailLookupKey(' Ali@X.com'),
        'e_f045823ed1552b4e8895a6563db1e1f3759870de035d527aa700de3c7746a106');
    expect(phoneLookupKey('0555 111 22 33'),
        'p_4ffa56f176c1c6f35e8c9ffdcdb59257fd98dd60efd5fae92c427915c45a47af');
  });

  test('profilde e-posta/telefon tutulmaz; eski alanlar yazımda silinir', () async {
    await db.doc('users/c').set({'displayName': 'Cem', 'email': 'c@x', 'phone': '+90'});
    await users.setGhostMode('c', true);
    final d = (await db.doc('users/c').get()).data()!;
    expect(d.containsKey('email') || d.containsKey('phone'), isFalse);
    expect(d['ghost'], isTrue);
    final a = (await db.doc('users/a').get()).data()!;
    expect(a.keys, isNot(contains('email')));
    // Arama kayıtlarında da açık e-posta yok, sadece uid.
    final lookups = await db.collection('lookup').get();
    expect(lookups.docs.map((d) => d.data()),
        everyElement(equals({'uid': anything})));
    expect(lookups.docs.map((d) => d.id).join(), isNot(contains('@')));
  });

  test('doğrulanmamış e-postayla aranamaz', () async {
    await users.saveProfile(const AppUser(uid: 'c', displayName: 'Cem'));
    await users.ensureLookups(const AuthUser(uid: 'c', email: 'cem@x.com'));
    expect(await users.search('cem@x.com'), isEmpty);
    await users.ensureLookups(
        const AuthUser(uid: 'c', email: 'cem@x.com', emailVerified: true));
    expect((await users.search('cem@x.com')).single.uid, 'c');
  });

  test('hesabı silme: bütün iz silinir, başkalarının verisi kalır (D38)', () async {
    final meetups = MeetupRepository(db);
    final locations = LocationRepository(db);
    await users.saveProfile(const AppUser(uid: 'c', displayName: 'Cem'));
    await friends.sendRequest(from: 'a', to: 'b', fromName: 'Ali');
    await friends.accept((await friends.watchIncoming('b').first).single);
    await friends.sendRequest(from: 'a', to: 'c', fromName: 'Ali');
    await friends.sendRequest(from: 'c', to: 'b', fromName: 'Cem');
    await locations.publish(UserLocation(
        uid: 'a', point: const GeoPoint(41, 29), updatedAt: DateTime.now()));
    await locations.publishApprox('a', const GeoPoint(41.005, 29.006), DateTime.now());
    await locations.publishApprox('b', const GeoPoint(40.515, 28.516), DateTime.now());
    final own = await meetups.create(
        ownerId: 'a', ownerName: 'Ali', title: 'Kahve',
        point: const GeoPoint(41, 29), inviteeUids: ['b'],
        duration: const Duration(hours: 1));
    final invited = await meetups.create(
        ownerId: 'b', ownerName: 'Banu', title: 'Yürüyüş',
        point: const GeoPoint(41, 29), inviteeUids: ['a', 'c'],
        duration: const Duration(hours: 1));
    await meetups.publishProgress(invited, 'a', MeetupProgress(
        distanceM: 10, etaS: 5, updatedAt: DateTime.now(), arrived: false));
    // Buluşma sohbeti (D122): kendi buluşmamda herkesinki, davetli olduğumda
    // yalnız benimki silinir.
    final chat = ChatRepository(db);
    final until = DateTime.now().add(const Duration(hours: 1));
    await chat.send(meetupId: own, from: 'b', name: 'Banu', text: 'b', meetupExpiresAt: until);
    await chat.send(meetupId: invited, from: 'a', name: 'Ali', text: 'a', meetupExpiresAt: until);
    await chat.send(meetupId: invited, from: 'c', name: 'Cem', text: 'c', meetupExpiresAt: until);
    // Birebir sohbet (D130): a ile b yazıştı; b ile c'nin sohbeti ayrı.
    final direct = DirectChatRepository(db);
    await direct.send(me: 'a', peer: 'b', name: 'Ali', text: 'selam');
    await direct.send(me: 'b', peer: 'a', name: 'Banu', text: 'merhaba');
    await direct.send(me: 'b', peer: 'c', name: 'Banu', text: 'cem?');

    await StatusRepository(db).set('a', emoji: '🙋', preset: StatusPreset.available, hours: 1);
    await StatusRepository(db).set('b', emoji: '🙋', preset: StatusPreset.available, hours: 1);
    // "Geliyorum" yanıtları (D65): b'nin a'ya, a'nın b'ye ve c'nin b'ye.
    Future<UserStatus> statusOf(String uid) async =>
        UserStatus.fromMap(uid, (await db.doc('statuses/$uid').get()).data()!);
    await StatusRepository(db).reply('a', 'b', await statusOf('a'));
    await StatusRepository(db).reply('b', 'a', await statusOf('b'));
    await StatusRepository(db).reply('b', 'c', await statusOf('b'));
    await ConsentRepository(db).accept('a', locale: 'tr');
    await ConsentRepository(db).accept('b', locale: 'tr');
    await SafetyRepository(db).block('a', 'x');
    await SafetyRepository(db).report(from: 'a', target: 'x', reason: ReportReason.spam);
    await SafetyRepository(db).report(from: 'b', target: 'a', reason: ReportReason.other);
    // Tepkiler (D109): b'den bana, benden b'ye, c'den b'ye.
    final pokes = PokeRepository(db);
    await pokes.send(from: 'b', to: 'a', emoji: '👋');
    await pokes.send(from: 'a', to: 'b', emoji: '🔥');
    await pokes.send(from: 'c', to: 'b', emoji: '😂');

    const me = AuthUser(
        uid: 'a', email: 'ali@x.com', phone: '+905551112233', emailVerified: true);
    await AccountRepository(db).deleteAllData(me);

    for (final path in [
      'users/a', 'locations/a', 'approxLocations/a', 'statuses/a',
      'users/a/friends/b', 'users/b/friends/a',
      'friendRequests/a_c', 'meetups/$own',
      'lookup/${emailLookupKey('ali@x.com')}',
      'lookup/${phoneLookupKey('+905551112233')}',
      'users/a/private/consent',
      'users/a/blocked/x',
      'statuses/a/replies/b',
      'statuses/b/replies/a',
      'users/a/pokes/b',
      'users/b/pokes/a',
      'users/a/threads/b',
      'users/b/threads/a',
    ]) {
      expect((await db.doc(path).get()).exists, isFalse, reason: path);
    }
    // Birebir sohbette yalnız benim mesajım gider; Banu'nunki onun verisi (TTL).
    expect([for (final d in (await db.collection('chats/a~b/messages').get()).docs) d['from']],
        ['b']);
    expect((await db.collection('chats/b~c/messages').get()).docs, hasLength(1));
    expect((await db.doc('users/b/threads/c').get()).exists, isTrue);
    expect((await db.doc('users/c/threads/b').get()).exists, isTrue);
    expect((await db.collection('meetups/$own/messages').get()).docs, isEmpty);
    expect([for (final d in (await db.collection('meetups/$invited/messages').get()).docs) d['from']],
        ['c']);
    final m = (await db.doc('meetups/$invited').get()).data()!;
    expect(m['invitees'], ['b', 'c']);
    expect((m['participants'] as Map).containsKey('a'), isFalse);
    expect((m['progress'] as Map).containsKey('a'), isFalse);
    // Başkalarına ait olanlar yerinde.
    expect((await db.doc('users/b').get()).exists, isTrue);
    expect((await db.doc('users/b/private/consent').get()).exists, isTrue);
    expect((await db.doc('statuses/b').get()).exists, isTrue);
    expect((await db.doc('statuses/b/replies/c').get()).exists, isTrue);
    expect((await db.doc('users/b/pokes/c').get()).exists, isTrue);
    expect((await db.doc('approxLocations/b').get()).exists, isTrue);
    final reports = (await db.collection('reports').get()).docs.map((d) => d['from']);
    expect(reports, ['b']);
    expect((await db.doc('friendRequests/c_b').get()).exists, isTrue);
    expect((await users.search('banu@x.com')).single.uid, 'b');
    expect(await users.search('ali@x.com'), isEmpty);
  });

  test('engelle: arkadaşlık ve iki yöndeki istekler silinir; engel kalkar (D43)', () async {
    final safety = SafetyRepository(db);
    await users.saveProfile(const AppUser(uid: 'c', displayName: 'Cem'));
    await friends.sendRequest(from: 'a', to: 'b', fromName: 'Ali');
    await friends.accept((await friends.watchIncoming('b').first).single);
    await friends.sendRequest(from: 'b', to: 'c', fromName: 'Banu');
    await friends.sendRequest(from: 'c', to: 'a', fromName: 'Cem');

    await safety.block('a', 'b');
    await safety.block('a', 'c');
    expect(await safety.watchBlocked('a').first, {'b', 'c'});
    for (final p in ['users/a/friends/b', 'users/b/friends/a', 'friendRequests/c_a']) {
      expect((await db.doc(p).get()).exists, isFalse, reason: p);
    }
    // Başkaları arasındaki istek kalır.
    expect((await db.doc('friendRequests/b_c').get()).exists, isTrue);

    await safety.unblock('a', 'c');
    expect(await safety.watchBlocked('a').first, {'b'});
  });

  test('şikâyet: neden, kısaltılmış not, gönderen (D43)', () async {
    final safety = SafetyRepository(db);
    await safety.report(
        from: 'a', target: 'b', reason: ReportReason.harassment, note: 'x' * 600);
    await safety.report(from: 'a', target: 'b', reason: ReportReason.spam, note: '  ');
    final all = (await db.collection('reports').get()).docs.map((d) => d.data()).toList();
    expect(all, hasLength(2));
    final h = all.firstWhere((d) => d['reason'] == 'harassment');
    expect(h['from'], 'a');
    expect(h['target'], 'b');
    expect((h['note'] as String).length, SafetyRepository.maxNoteLength);
    expect(all.firstWhere((d) => d['reason'] == 'spam').containsKey('note'), isFalse);
  });

  test('istek gönderirken ters istek sorguyla bulunur ve kabul edilir', () async {
    await friends.sendRequest(from: 'b', to: 'a', fromName: 'Banu');
    final r = await friends.sendRequest(from: 'a', to: 'b', fromName: 'Ali');
    expect(r, FriendRequestResult.accepted);
    expect((await db.doc('users/a/friends/b').get()).exists, isTrue);
    expect((await db.collection('friendRequests').get()).docs, isEmpty);
  });

  test('kendiliğinden silme alanları: konum 7 gün, buluşma bitiş + 1 gün, istek 30 gün (D44)',
      () async {
    final t = DateTime(2026, 12, 10, 12);
    await LocationRepository(db).publish(
        UserLocation(uid: 'a', point: const GeoPoint(41, 29), updatedAt: t));
    final loc = (await db.doc('locations/a').get()).data()!;
    expect((loc['expireAt'] as Timestamp).toDate(), t.add(const Duration(days: 7)));
    await LocationRepository(db).publishApprox('a', const GeoPoint(41.005, 29.006), t);
    final approx = (await db.doc('approxLocations/a').get()).data()!;
    expect(approx.keys.toSet(), {'lat', 'lng', 'updatedAt', 'expireAt'},
        reason: 'yalnız semt: doğruluk, hız, yön yok (D110)');
    expect((approx['expireAt'] as Timestamp).toDate(), t.add(const Duration(days: 7)));

    final id = await MeetupRepository(db).create(
        ownerId: 'a', ownerName: 'Ali', title: 'Kahve',
        point: const GeoPoint(41, 29), inviteeUids: ['b'],
        duration: const Duration(hours: 2));
    final m = (await db.doc('meetups/$id').get()).data()!;
    expect(
      (m['expireAt'] as Timestamp).toDate().difference((m['expiresAt'] as Timestamp).toDate()),
      const Duration(days: 1),
    );

    await friends.sendRequest(from: 'a', to: 'b', fromName: 'Ali');
    final r = (await db.doc('friendRequests/a_b').get()).data()!;
    final left = (r['expireAt'] as Timestamp).toDate().difference(DateTime.now());
    expect(left.inDays, inInclusiveRange(29, 30));
  });

  test('açık rıza kaydı: sürüm, dil, 13+, kullanım koşulları (D42, D68)', () async {
    final consent = ConsentRepository(db);
    expect(await consent.watchAcceptedVersion('a').first, isNull);
    await consent.accept('a', locale: 'en');
    expect(await consent.watchAcceptedVersion('a').first, ConsentRepository.currentVersion);
    final d = (await db.doc('users/a/private/consent').get()).data()!;
    expect(d.keys.toSet(), {'version', 'acceptedAt', 'locale', 'ageConfirmed', 'termsAccepted'});
    expect(d['termsAccepted'], isTrue);
    expect(d['locale'], 'en');
    expect(d['ageConfirmed'], isTrue);
    await consent.delete('a');
    expect(await consent.watchAcceptedVersion('a').first, isNull);
  });

  test('istek → kabul: iki tarafta da arkadaşlık oluşur, istek silinir', () async {
    final r = await friends.sendRequest(from: 'a', to: 'b', fromName: 'Ali');
    expect(r, FriendRequestResult.sent);
    // Kabul edilmeden arkadaşlık yok.
    expect((await db.doc('users/a/friends/b').get()).exists, isFalse);
    final incoming = await friends.watchIncoming('b').first;
    expect(incoming.single.from, 'a');
    await friends.accept(incoming.single);
    final aSide = await db.doc('users/a/friends/b').get();
    final bSide = await db.doc('users/b/friends/a').get();
    expect(aSide.exists && bSide.exists, isTrue);
    expect(aSide.data()!['shareLocation'], isTrue);
    expect((await db.doc('friendRequests/a_b').get()).exists, isFalse);
    expect(await friends.sendRequest(from: 'a', to: 'b', fromName: 'Ali'),
        FriendRequestResult.alreadyFriends);
  });

  test('karşılıklı istek otomatik kabul olur; kendine istek olmaz', () async {
    await friends.sendRequest(from: 'a', to: 'b', fromName: 'Ali');
    expect(await friends.sendRequest(from: 'b', to: 'a', fromName: 'Banu'),
        FriendRequestResult.accepted);
    expect((await db.doc('users/b/friends/a').get()).exists, isTrue);
    expect(await friends.sendRequest(from: 'a', to: 'a', fromName: 'Ali'),
        FriendRequestResult.self);
  });

  test('reddetme / geri çekme ve paylaşımı tek kişiye kapatma', () async {
    await friends.sendRequest(from: 'a', to: 'b', fromName: 'Ali');
    await friends.deleteRequest(const FriendRequest(from: 'a', to: 'b', fromName: 'Ali'));
    expect(await friends.watchIncoming('b').first, isEmpty);

    await friends.sendRequest(from: 'a', to: 'b', fromName: 'Ali');
    await friends.accept((await friends.watchIncoming('b').first).single);
    await friends.setShareLocation('a', 'b', false);
    final list = await friends.watchFriends('a').first;
    expect(list.single.shareLocation, isFalse);
    await friends.removeFriend('a', 'b');
    expect(await friends.watchFriends('a').first, isEmpty);
    expect(await friends.watchFriends('b').first, isEmpty);
  });

  test('konum yayınla / izle / hayalet modda sil', () async {
    final repo = LocationRepository(db);
    final t = DateTime(2026, 5, 1, 10);
    await repo.publish(UserLocation(
        uid: 'a', point: const GeoPoint(41, 29), updatedAt: t, speedMps: 1.2));
    final loc = await repo.watch('a').first;
    expect(loc!.point, const GeoPoint(41, 29));
    expect(loc.updatedAt, t);
    await repo.clear('a');
    expect(await repo.watch('a').first, isNull);
  });

  test('buluşma: oluştur, davet yanıtla, ETA yayınla, bitir', () async {
    final repo = MeetupRepository(db);
    final id = await repo.create(
      ownerId: 'a',
      ownerName: 'Ali',
      title: 'Kahve',
      point: const GeoPoint(41, 29),
      inviteeUids: ['b'],
      duration: const Duration(hours: 2),
    );
    var m = (await repo.watchMine('b').first).single;
    expect(m.invitees, containsAll(['a', 'b']));
    expect(m.statusOf('a'), ParticipantStatus.accepted);
    expect(m.statusOf('b'), ParticipantStatus.invited);
    expect(m.isLive(DateTime.now()), isTrue);
    expect(m.isLive(DateTime.now().add(const Duration(hours: 3))), isFalse);

    await repo.respond(id, 'b', true);
    await repo.publishProgress(
      id,
      'b',
      MeetupProgress(distanceM: 500, etaS: 360, updatedAt: DateTime.now()),
    );
    m = (await repo.watchMine('b').first).single;
    expect(m.acceptedUids, containsAll(['a', 'b']));
    expect(m.progress['b']!.distanceM, 500);

    await repo.end(id);
    expect(await repo.watchMine('b').first, isEmpty);
  });
}
