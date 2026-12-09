import 'dart:convert';

import 'package:crypto/crypto.dart';

import 'app_user.dart';

/// Arkadaş bulma anahtarları: `lookup/{anahtar}` = `{uid}` (DECISIONS D37).
///
/// E-posta ve telefon Firestore'da açık metin olarak TUTULMAZ; yalnızca SHA-256
/// özetleri belge kimliği olur. firestore.rules aynı özeti Firebase Auth
/// jetonundaki (doğrulanmış) e-postadan/telefondan hesaplar, böylece kimse
/// başkasının e-postası/telefonu adına kayıt açamaz. Koleksiyon listelenemez:
/// arama yalnızca tam e-posta/telefon bilinirse sonuç verir.
String emailLookupKey(String email) => 'e_${_sha256(email.trim().toLowerCase())}';

/// Telefon önce E.164 biçimine getirilir (Firebase telefon girişiyle aynı).
String phoneLookupKey(String phone) => 'p_${_sha256(normalizePhone(phone))}';

/// Arama metni e-posta mı telefon mu? Uygun anahtarı döndürür.
String? lookupKeyForQuery(String query) {
  final q = query.trim();
  if (q.isEmpty) return null;
  if (q.contains('@')) return emailLookupKey(q);
  final digits = q.replaceAll(RegExp(r'\D'), '');
  if (digits.length < 7) return null;
  return phoneLookupKey(q);
}

String _sha256(String s) => sha256.convert(utf8.encode(s)).toString();
