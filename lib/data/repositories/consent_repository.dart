import 'package:cloud_firestore/cloud_firestore.dart';

/// Açık rıza (KVKK md. 5/6, GDPR md. 7) kaydı: `users/{uid}/private/consent`.
/// Yalnız sahibi okur ve yazar (firestore.rules). DECISIONS D42.
class ConsentRepository {
  ConsentRepository(this._db);

  /// Rıza metni ya da gizlilik politikası esaslı biçimde değişince artır:
  /// herkes yeni metni bir kez daha görüp onaylar.
  /// 2: yer arama (Photon), Google Maps'e aktarım ve durum eklendi (D51-D53).
  /// 3: kullanım koşulları eklendi; kayıtta ayrıca kabul edildikleri (D68).
  /// 4: çökme raporları (Firebase Crashlytics) eklendi (D73).
  static const currentVersion = 4;

  final FirebaseFirestore _db;

  DocumentReference<Map<String, dynamic>> _doc(String uid) =>
      _db.collection('users').doc(uid).collection('private').doc('consent');

  /// Kişinin onayladığı en son sürüm (hiç onaylamadıysa null).
  Stream<int?> watchAcceptedVersion(String uid) => _doc(uid)
      .snapshots()
      .map((s) => s.exists ? (s.data()?['version'] as num?)?.toInt() : null);

  Future<void> accept(String uid, {required String locale}) => _doc(uid).set({
        'version': currentVersion,
        'acceptedAt': FieldValue.serverTimestamp(),
        'locale': locale,
        'ageConfirmed': true,
        'termsAccepted': true,
      });

  Future<void> delete(String uid) => _doc(uid).delete();
}
