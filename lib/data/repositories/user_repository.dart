import 'package:cloud_firestore/cloud_firestore.dart';

import '../../core/auth/auth_service.dart';
import '../models/app_user.dart';
import '../models/contact_lookup.dart';

class UserRepository {
  UserRepository(this._db);

  final FirebaseFirestore _db;

  CollectionReference<Map<String, dynamic>> get _users =>
      _db.collection('users');

  CollectionReference<Map<String, dynamic>> get _lookup =>
      _db.collection('lookup');

  Stream<AppUser?> watchUser(String uid) => _users
      .doc(uid)
      .snapshots()
      .map((s) => s.exists ? AppUser.fromDoc(s) : null);

  /// Sunucuya bağlı mıyız (D64)? Kendi profil belgemin anlık görüntüsü
  /// önbellekten geliyorsa çevrimdışıyız. Firestore aynı belgeye açılmış
  /// dinleyicileri tek bağlantıda birleştirir; ek ağ trafiği yok.
  Stream<bool> watchOnline(String uid) => _users
      .doc(uid)
      .snapshots(includeMetadataChanges: true)
      .map((s) => !s.metadata.isFromCache)
      .handleError((Object _) {});

  Future<AppUser?> getUser(String uid) async {
    final s = await _users.doc(uid).get();
    return s.exists ? AppUser.fromDoc(s) : null;
  }

  /// Profil alanlarını birleştirerek yazar. Eski sürümlerin profile yazdığı
  /// e-posta/telefon alanları her yazımda silinir (kurallar artık bu alanları
  /// kabul etmiyor, DECISIONS D37).
  Future<void> _merge(String uid, Map<String, dynamic> data) =>
      _users.doc(uid).set({
        ...data,
        'email': FieldValue.delete(),
        'phone': FieldValue.delete(),
      }, SetOptions(merge: true));

  Future<void> saveProfile(AppUser user) => _merge(user.uid, user.toMap());

  Future<void> setGhostMode(String uid, bool ghost) =>
      _merge(uid, {'ghost': ghost});

  /// Hesabı silme: profil belgesi.
  Future<void> deleteProfile(String uid) => _users.doc(uid).delete();

  /// Bu oturumun arkadaş bulma anahtarları: doğrulanmış e-posta ve telefon.
  static List<String> lookupKeysFor(AuthUser user) => [
        if (user.email != null && user.emailVerified) emailLookupKey(user.email!),
        if (user.phone != null && user.phone!.isNotEmpty) phoneLookupKey(user.phone!),
      ];

  /// Arkadaşlarım beni e-postam/telefonumla bulabilsin diye `lookup/`
  /// kayıtlarını yazar. Zaten bana aitse yazmaz (gereksiz yazım yok).
  /// Kural reddederse (ör. e-posta doğrulanmamış) sessizce geçer.
  Future<void> ensureLookups(AuthUser user) async {
    for (final key in lookupKeysFor(user)) {
      try {
        final s = await _lookup.doc(key).get();
        if (s.data()?['uid'] == user.uid) continue;
        await _lookup.doc(key).set({'uid': user.uid});
      } catch (_) {
        // Bir sonraki açılışta tekrar denenir.
      }
    }
  }

  /// Kendime ait arama kayıtlarını siler (hesabı silme).
  Future<void> removeLookups(AuthUser user) async {
    for (final key in lookupKeysFor(user)) {
      final ref = _lookup.doc(key);
      final s = await ref.get();
      if (s.exists && s.data()?['uid'] == user.uid) await ref.delete();
    }
  }

  /// E-posta ya da telefonla kullanıcı arar (tam eşleşme, büyük/küçük harf ve
  /// telefon biçimi fark etmez). Kullanıcı listesi hiçbir zaman çekilmez.
  Future<List<AppUser>> search(String query) async {
    final key = lookupKeyForQuery(query);
    if (key == null) return const [];
    final hit = await _lookup.doc(key).get();
    final uid = hit.data()?['uid'] as String?;
    if (uid == null) return const [];
    final user = await getUser(uid);
    return user == null ? const [] : [user];
  }
}
