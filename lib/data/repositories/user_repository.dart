import 'package:cloud_firestore/cloud_firestore.dart';

import '../models/app_user.dart';

class UserRepository {
  UserRepository(this._db);

  final FirebaseFirestore _db;

  CollectionReference<Map<String, dynamic>> get _users =>
      _db.collection('users');

  Stream<AppUser?> watchUser(String uid) => _users
      .doc(uid)
      .snapshots()
      .map((s) => s.exists ? AppUser.fromDoc(s) : null);

  Future<AppUser?> getUser(String uid) async {
    final s = await _users.doc(uid).get();
    return s.exists ? AppUser.fromDoc(s) : null;
  }

  Future<void> saveProfile(AppUser user) =>
      _users.doc(user.uid).set(user.toMap(), SetOptions(merge: true));

  Future<void> setGhostMode(String uid, bool ghost) =>
      _users.doc(uid).set({'ghost': ghost}, SetOptions(merge: true));

  /// E-posta ya da telefonla kullanıcı arar (tam eşleşme).
  Future<List<AppUser>> search(String query) async {
    final q = query.trim();
    if (q.isEmpty) return const [];
    final QuerySnapshot<Map<String, dynamic>> snap;
    if (q.contains('@')) {
      snap = await _users.where('email', isEqualTo: q.toLowerCase()).limit(5).get();
    } else {
      snap = await _users.where('phone', isEqualTo: normalizePhone(q)).limit(5).get();
    }
    return snap.docs.map(AppUser.fromDoc).toList();
  }
}
