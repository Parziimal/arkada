// D104: "Verilerimi indir" — kişinin bütün verisi tek JSON'da; başkalarının
// verisi (konumu, rızası, başkasına isteği, hakkındaki şikâyet) yok.
import 'dart:convert';

import 'package:arkada/core/auth/auth_service.dart';
import 'package:arkada/core/geo/geo.dart';
import 'package:arkada/data/models/app_user.dart';
import 'package:arkada/data/models/contact_lookup.dart';
import 'package:arkada/data/models/user_location.dart';
import 'package:arkada/data/models/user_status.dart';
import 'package:arkada/data/repositories/chat_repository.dart';
import 'package:arkada/data/repositories/consent_repository.dart';
import 'package:arkada/data/repositories/data_export_repository.dart';
import 'package:arkada/data/repositories/direct_chat_repository.dart';
import 'package:arkada/data/repositories/friend_repository.dart';
import 'package:arkada/data/repositories/invite_repository.dart';
import 'package:arkada/data/repositories/location_repository.dart';
import 'package:arkada/data/repositories/meetup_repository.dart';
import 'package:arkada/data/repositories/poke_repository.dart';
import 'package:arkada/data/repositories/safety_repository.dart';
import 'package:arkada/data/repositories/status_repository.dart';
import 'package:arkada/data/repositories/user_repository.dart';
import 'package:fake_cloud_firestore/fake_cloud_firestore.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('bütün verim var, başkalarınınki yok; JSON geçerli', () async {
    final db = FakeFirebaseFirestore();
    final users = UserRepository(db);
    final friends = FriendRepository(db);
    const me = AuthUser(uid: 'a', email: 'ali@x.com', phone: '+905551112233', emailVerified: true);
    await users.saveProfile(const AppUser(uid: 'a', displayName: 'Ali'));
    await users.saveProfile(const AppUser(uid: 'b', displayName: 'Banu'));
    await users.saveProfile(const AppUser(uid: 'c', displayName: 'Cem'));
    await users.ensureLookups(me);
    await users.ensureLookups(const AuthUser(uid: 'b', email: 'banu@x.com', emailVerified: true));
    await friends.sendRequest(from: 'a', to: 'b', fromName: 'Ali');
    await friends.accept((await friends.watchIncoming('b').first).single);
    await friends.sendRequest(from: 'a', to: 'c', fromName: 'Ali');
    await friends.sendRequest(from: 'c', to: 'b', fromName: 'Cem');
    final locations = LocationRepository(db);
    await locations.publish(UserLocation(uid: 'a', point: const GeoPoint(41, 29), updatedAt: DateTime.now()));
    await locations.publish(UserLocation(uid: 'b', point: const GeoPoint(40.5, 28.5), updatedAt: DateTime.now()));
    await locations.publishApprox('a', const GeoPoint(41.005, 29.006), DateTime.now());
    await locations.publishApprox('b', const GeoPoint(40.515, 28.516), DateTime.now());
    final meetups = MeetupRepository(db);
    final own = await meetups.create(
        ownerId: 'a', ownerName: 'Ali', title: 'Kahve',
        point: const GeoPoint(41, 29), inviteeUids: ['b'], duration: const Duration(hours: 1));
    await meetups.create(
        ownerId: 'b', ownerName: 'Banu', title: 'Yalnız Banu',
        point: const GeoPoint(41, 29), inviteeUids: ['c'], duration: const Duration(hours: 1));
    // Buluşma sohbeti (D122): benim mesajım dışa aktarılır, Banu'nunki değil.
    final chat = ChatRepository(db);
    final until = DateTime.now().add(const Duration(hours: 1));
    await chat.send(meetupId: own, from: 'a', name: 'Ali', text: 'Yoldayım 🚶', meetupExpiresAt: until);
    await chat.send(meetupId: own, from: 'b', name: 'Banu', text: 'Banu yazdı', meetupExpiresAt: until);
    // Birebir sohbet (D130): yazdığım mesaj ve sohbet dizinim; Banu'nunki değil.
    final direct = DirectChatRepository(db);
    await direct.send(me: 'a', peer: 'b', name: 'Ali', text: 'Neredesin?');
    await direct.send(me: 'b', peer: 'a', name: 'Banu', text: 'Banu yazdı DM');
    final statuses = StatusRepository(db);
    await statuses.set('a', emoji: '🙋', preset: StatusPreset.available, hours: 1);
    await statuses.set('b', emoji: '🙋', preset: StatusPreset.available, hours: 1);
    Future<UserStatus> statusOf(String uid) async =>
        UserStatus.fromMap(uid, (await db.doc('statuses/$uid').get()).data()!);
    await statuses.reply('a', 'b', await statusOf('a')); // b → benim durumuma
    await statuses.reply('b', 'a', await statusOf('b')); // ben → b'nin durumuna
    await ConsentRepository(db).accept('a', locale: 'tr');
    await ConsentRepository(db).accept('b', locale: 'tr');
    await SafetyRepository(db).block('a', 'x');
    await SafetyRepository(db).report(from: 'a', target: 'x', reason: ReportReason.spam);
    await SafetyRepository(db).report(from: 'b', target: 'a', reason: ReportReason.other);
    final invite = await InviteRepository(db).mine('a', 'Ali');
    final pokes = PokeRepository(db);
    await pokes.send(from: 'b', to: 'a', emoji: '🔥'); // bana
    await pokes.send(from: 'a', to: 'b', emoji: '🤗'); // benden
    await pokes.send(from: 'c', to: 'b', emoji: '😂'); // başkaları arasında

    final data = await DataExportRepository(db).collect(me, now: DateTime.utc(2026, 12, 12, 20));
    // Dosyaya yazılan metin geçerli JSON ve aynı içerik.
    final json = jsonDecode(DataExportRepository.encode(data)) as Map<String, dynamic>;

    expect(json['format'], 'arkada-export-5');
    expect(json['exportedAt'], '2026-12-12T20:00:00.000Z');
    expect(json['account'], {'uid': 'a', 'email': 'ali@x.com', 'phone': '+905551112233'});
    expect(json['profile']['displayName'], 'Ali');
    expect(json['consent']['locale'], 'tr');
    expect(json['consent']['acceptedAt'], isA<String>(), reason: 'zaman ISO metni');
    expect(json['location']['lat'], 41);
    expect(json['approxLocation']['lat'], 41.005);
    expect(json['status']['preset'], 'available');
    expect([for (final r in json['repliesToMyStatus']) r['id']], ['b']);
    expect([for (final r in json['myRepliesToFriends']) r['to']], ['b']);
    expect([for (final p in json['pokesToMe']) (p['id'], p['emoji'])], [('b', '🔥')]);
    expect([for (final p in json['myPokesToFriends']) (p['to'], p['emoji'])], [('b', '🤗')]);
    expect([for (final f in json['friends']) (f['id'], f['displayName'])], [('b', 'Banu')]);
    expect([for (final r in json['friendRequests']['sent']) r['to']], ['c']);
    expect(json['friendRequests']['received'], isEmpty);
    expect([for (final m in json['meetups']) m['id']], [own]);
    expect([for (final m in json['myMeetupMessages']) (m['meetup'], m['text'])], [(own, 'Yoldayım 🚶')]);
    expect([for (final m in json['myDirectMessages']) (m['to'], m['text'])], [('b', 'Neredesin?')]);
    expect([for (final t in json['chatThreads']) (t['id'], t['from'])], [('b', 'b')]);
    expect([for (final b in json['blocked']) b['id']], ['x']);
    expect([for (final r in json['reports']) (r['from'], r['target'])], [('a', 'x')]);
    expect([for (final i in json['invites']) i['id']], [invite.code]);
    expect({for (final k in json['searchKeys']) k['key']},
        {emailLookupKey('ali@x.com'), phoneLookupKey('+905551112233')});

    // Başkalarının verisi yok.
    final text = jsonEncode(json);
    expect(text.contains('40.5'), isFalse, reason: "Banu'nun konumu");
    expect(text.contains('28.516'), isFalse, reason: "Banu'nun yaklaşık konumu");
    expect(text.contains('Yalnız Banu'), isFalse, reason: 'davetli olmadığım buluşma');
    expect(text.contains(emailLookupKey('banu@x.com')), isFalse);
    expect(text.contains('😂'), isFalse, reason: 'başkaları arasındaki tepki');
    expect(text.contains('Banu yazdı'), isFalse, reason: 'başkasının sohbet mesajı');
    expect([for (final r in json['reports']) r['from']], everyElement('a'),
        reason: 'hakkımdaki şikâyet gizli (D43)');
  });

  test('yeni hesap: boş alanlar boş, hata yok', () async {
    final db = FakeFirebaseFirestore();
    await UserRepository(db).saveProfile(const AppUser(uid: 'n', displayName: 'Yeni'));
    final data = await DataExportRepository(db).collect(const AuthUser(uid: 'n'));
    expect(data['location'], isNull);
    expect(data['approxLocation'], isNull);
    expect(data['status'], isNull);
    expect(data['friends'], isEmpty);
    expect(data['account'], {'uid': 'n'});
    expect(() => DataExportRepository.encode(data), returnsNormally);
  });
}
