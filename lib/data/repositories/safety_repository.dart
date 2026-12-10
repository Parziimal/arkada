import 'package:cloud_firestore/cloud_firestore.dart';

/// Şikâyet nedenleri (firestore.rules ile aynı liste).
enum ReportReason { spam, inappropriate, harassment, other }

/// Engelleme ve şikâyet (DECISIONS D43).
///
/// - `users/{me}/blocked/{other}`: yalnız ben görürüm. Engellenen kişi bana
///   istek gönderemez (kural), ben de ona gönderemem.
/// - `reports/{id}`: yalnız oluşturulur; geliştirici Firebase konsolundan bakar.
class SafetyRepository {
  SafetyRepository(this._db);

  final FirebaseFirestore _db;

  /// Not alanının en uzun hâli (kurallarla aynı).
  static const maxNoteLength = 500;

  CollectionReference<Map<String, dynamic>> _blocked(String uid) =>
      _db.collection('users').doc(uid).collection('blocked');

  CollectionReference<Map<String, dynamic>> get _requests =>
      _db.collection('friendRequests');

  CollectionReference<Map<String, dynamic>> get _reports =>
      _db.collection('reports');

  Stream<Set<String>> watchBlocked(String uid) => _blocked(uid)
      .snapshots()
      .map((s) => s.docs.map((d) => d.id).toSet());

  /// Engeller: önce engel kaydı (yeni istek gelemesin), sonra arkadaşlık iki
  /// taraftan, sonra aradaki istekler silinir. Konumum anında görünmez olur.
  Future<void> block(String me, String other) async {
    await _blocked(me).doc(other).set({'createdAt': FieldValue.serverTimestamp()});
    final friends = _db.batch()
      ..delete(_db.collection('users').doc(me).collection('friends').doc(other))
      ..delete(_db.collection('users').doc(other).collection('friends').doc(me));
    await friends.commit();
    // İstekleri kimliğiyle değil sorguyla bul: yoksa kurallar okumayı reddeder.
    for (final (from, to) in [(me, other), (other, me)]) {
      final q = await _requests
          .where('from', isEqualTo: from)
          .where('to', isEqualTo: to)
          .get();
      for (final d in q.docs) {
        await d.reference.delete();
      }
    }
  }

  Future<void> unblock(String me, String other) =>
      _blocked(me).doc(other).delete();

  Future<void> report({
    required String from,
    required String target,
    required ReportReason reason,
    String? note,
  }) {
    final n = note?.trim() ?? '';
    return _reports.add({
      'from': from,
      'target': target,
      'reason': reason.name,
      if (n.isNotEmpty)
        'note': n.length > maxNoteLength ? n.substring(0, maxNoteLength) : n,
      'createdAt': FieldValue.serverTimestamp(),
    });
  }

  /// Hesabı silerken: engel listem ve gönderdiğim şikâyetler.
  Future<void> deleteMine(String uid) async {
    const server = GetOptions(source: Source.server);
    final blocked = await _blocked(uid).get(server);
    final reports = await _reports.where('from', isEqualTo: uid).get(server);
    for (final d in [...blocked.docs, ...reports.docs]) {
      await d.reference.delete();
    }
  }
}
