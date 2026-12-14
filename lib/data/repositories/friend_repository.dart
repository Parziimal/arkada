import 'package:cloud_firestore/cloud_firestore.dart';

import '../models/friendship.dart';

/// Arkadaşlık istekleri ve arkadaşlıklar.
///
/// Güvenlik: arkadaşlık belgeleri sadece isteğin ALICISI tarafından ve istek
/// varken oluşturulabilir (firestore.rules). Kabul edilmeden konum görünmez.
class FriendRepository {
  FriendRepository(this._db);

  final FirebaseFirestore _db;

  CollectionReference<Map<String, dynamic>> get _requests =>
      _db.collection('friendRequests');

  CollectionReference<Map<String, dynamic>> friendsOf(String uid) =>
      _db.collection('users').doc(uid).collection('friends');

  Stream<List<Friendship>> watchFriends(String uid) =>
      friendsOf(uid).snapshots().map(
            (s) => s.docs.map((d) => Friendship.fromDoc(uid, d)).toList(),
          );

  /// Arkadaşın beni gördüğü/görmediği bilgisini değil, onun BANA paylaşımını izler.
  Stream<Friendship?> watchFriendSide(String me, String friend) =>
      friendsOf(friend).doc(me).snapshots().map(
            (s) => s.exists ? Friendship.fromDoc(friend, s) : null,
          );

  Stream<List<FriendRequest>> watchIncoming(String uid) => _requests
      .where('to', isEqualTo: uid)
      .snapshots()
      .map((s) => s.docs.map(FriendRequest.fromDoc).toList());

  Stream<List<FriendRequest>> watchOutgoing(String uid) => _requests
      .where('from', isEqualTo: uid)
      .snapshots()
      .map((s) => s.docs.map(FriendRequest.fromDoc).toList());

  /// İstek gönderir. Karşı taraf zaten bana istek gönderdiyse doğrudan kabul eder.
  Future<FriendRequestResult> sendRequest({
    required String from,
    required String to,
    required String fromName,
    String? toName,
  }) async {
    if (from == to) return FriendRequestResult.self;
    final existing = await friendsOf(from).doc(to).get();
    if (existing.exists) return FriendRequestResult.alreadyFriends;
    // Karşı taraf bana zaten istek gönderdi mi? Belgeyi kimliğiyle okumak
    // olmaz: yoksa kurallar okumayı reddeder (resource == null). Sorgu
    // kısıtları ise kuralı karşılıyor (to == ben).
    final reverse = await _requests
        .where('from', isEqualTo: to)
        .where('to', isEqualTo: from)
        .limit(1)
        .get();
    if (reverse.docs.isNotEmpty) {
      await accept(FriendRequest.fromDoc(reverse.docs.first));
      return FriendRequestResult.accepted;
    }
    await _requests.doc(FriendRequest.idFor(from, to)).set(
          FriendRequest(from: from, to: to, fromName: fromName, toName: toName)
              .toMap(),
        );
    return FriendRequestResult.sent;
  }

  /// İsteği kabul eder (sadece alıcı çağırabilir — kurallarla zorunlu).
  Future<void> accept(FriendRequest request) async {
    final batch = _db.batch();
    final now = FieldValue.serverTimestamp();
    batch.set(friendsOf(request.to).doc(request.from), {
      'since': now,
      'shareLocation': true,
    });
    batch.set(friendsOf(request.from).doc(request.to), {
      'since': now,
      'shareLocation': true,
    });
    batch.delete(_requests.doc(request.id));
    await batch.commit();
  }

  /// Gelen isteği reddeder ya da giden isteği geri çeker.
  Future<void> deleteRequest(FriendRequest request) =>
      _requests.doc(request.id).delete();

  /// Konumumu bu arkadaşla paylaşıp paylaşmama.
  Future<void> setShareLocation(String me, String friend, bool share) =>
      friendsOf(me).doc(friend).update({'shareLocation': share});

  /// Bu arkadaş konumumu yalnız semt kadar mı görsün (D110).
  Future<void> setApprox(String me, String friend, bool approx) =>
      friendsOf(me).doc(friend).update({'approx': approx});

  /// [friend] durumumu görsün mü (D136). Konumu görmeyen zaten göremez.
  Future<void> setStatusVisible(String me, String friend, bool visible) =>
      friendsOf(me).doc(friend).update({'noStatus': !visible});

  /// Arkadaşlıktan çıkar (iki taraf da silinir).
  Future<void> removeFriend(String me, String friend) async {
    final batch = _db.batch();
    batch.delete(friendsOf(me).doc(friend));
    batch.delete(friendsOf(friend).doc(me));
    await batch.commit();
  }
}

enum FriendRequestResult { sent, accepted, alreadyFriends, self }
