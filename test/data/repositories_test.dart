import 'package:arkada_takip/core/geo/geo.dart';
import 'package:arkada_takip/data/models/app_user.dart';
import 'package:arkada_takip/data/models/friendship.dart';
import 'package:arkada_takip/data/models/meetup.dart';
import 'package:arkada_takip/data/models/user_location.dart';
import 'package:arkada_takip/data/repositories/friend_repository.dart';
import 'package:arkada_takip/data/repositories/location_repository.dart';
import 'package:arkada_takip/data/repositories/meetup_repository.dart';
import 'package:arkada_takip/data/repositories/user_repository.dart';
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
    await users.saveProfile(const AppUser(
        uid: 'a', displayName: 'Ali', email: 'Ali@X.com', phone: '0555 111 22 33'));
    await users.saveProfile(const AppUser(uid: 'b', displayName: 'Banu', email: 'banu@x.com'));
  });

  test('telefon normalizasyonu', () {
    expect(normalizePhone('0555 111 22 33'), '+905551112233');
    expect(normalizePhone('5551112233'), '+905551112233');
    expect(normalizePhone('+90 (555) 111-22-33'), '+905551112233');
    expect(normalizePhone('0049 170 1234567'), '+491701234567');
  });

  test('e-posta (büyük/küçük harf duyarsız) ve telefonla arama', () async {
    expect((await users.search('ALI@x.com')).single.uid, 'a');
    expect((await users.search('+90 555 111 2233')).single.uid, 'a');
    expect(await users.search('yok@x.com'), isEmpty);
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
