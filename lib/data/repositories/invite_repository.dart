import 'package:cloud_firestore/cloud_firestore.dart';

import '../models/invite.dart';

/// Davet bağlantıları (D63). Kurallar: oluşturma ve silme sahibinden, okuma
/// koduyla tek tek (giriş yapmış herkes), listeleme yalnız sahibine.
class InviteRepository {
  InviteRepository(this._db, {DateTime Function()? clock}) : _clock = clock ?? DateTime.now;

  final FirebaseFirestore _db;
  final DateTime Function() _clock;

  CollectionReference<Map<String, dynamic>> get _invites => _db.collection('invites');

  /// Sahibinin hâlâ paylaşılabilir (süresine 6 saatten çok olan) davet
  /// bağlantısı; yoksa yenisi oluşturulur. [fresh]: eskileri silip yenisini
  /// oluştur (bağlantı yanlış yere gittiyse).
  Future<Invite> mine(String ownerUid, String ownerName, {bool fresh = false}) async {
    final now = _clock();
    final existing = await _invites.where('ownerUid', isEqualTo: ownerUid).get();
    Invite? usable;
    for (final doc in existing.docs) {
      final invite = Invite.fromDoc(doc);
      if (fresh || invite.isStale(now) || usable != null) {
        await doc.reference.delete();
      } else {
        usable = invite;
      }
    }
    if (usable != null) return usable;
    final invite = Invite(
      code: Invite.newCode(),
      ownerUid: ownerUid,
      ownerName: Invite.clipName(ownerName),
      expiresAt: now.add(Invite.lifetime),
    );
    await _invites.doc(invite.code).set({
      'ownerUid': invite.ownerUid,
      'ownerName': invite.ownerName,
      'createdAt': FieldValue.serverTimestamp(),
      'expiresAt': Timestamp.fromDate(invite.expiresAt),
    });
    return invite;
  }

  /// Koddaki davet; yoksa, süresi dolduysa ya da okunamıyorsa null.
  Future<Invite?> find(String code) async {
    if (!Invite.isValidCode(code)) return null;
    try {
      final doc = await _invites.doc(code).get();
      if (!doc.exists) return null;
      final invite = Invite.fromDoc(doc);
      return invite.isExpired(_clock()) ? null : invite;
    } on FirebaseException {
      return null;
    }
  }

  /// Hesap silinirken: sahibinin bütün davetleri.
  Future<void> deleteAllOf(String ownerUid) async {
    final mine = await _invites.where('ownerUid', isEqualTo: ownerUid).get();
    for (final doc in mine.docs) {
      await doc.reference.delete();
    }
  }
}
