import 'package:characters/characters.dart';
import 'package:cloud_firestore/cloud_firestore.dart';

/// `users/{uid}` — giriş yapmış herkesin uid ile okuyabildiği profil.
///
/// E-posta ve telefon burada TUTULMAZ (DECISIONS D37): arkadaş bulma
/// `lookup/` koleksiyonundaki özetlerle yapılır, kendi iletişim bilgim
/// oturumdan ([AuthUser]) okunur.
class AppUser {
  const AppUser({
    required this.uid,
    required this.displayName,
    this.photoBase64,
    this.emoji,
    this.colorValue,
  });

  /// firestore.rules ile aynı sınır (displayName ≤ 60).
  static const maxNameLength = 60;

  final String uid;
  final String displayName;

  /// 128 px JPEG, base64 (Storage yerine; bkz. DECISIONS D7).
  final String? photoBase64;

  /// Fotoğraf yoksa avatarda gösterilecek emoji (isteğe bağlı).
  final String? emoji;

  /// Avatar arka plan rengi (ARGB). Yoksa uid'den türetilir.
  final int? colorValue;

  /// Avatarda emoji yoksa görünen baş harfler: ad ve soyadın ilk harfi.
  /// Harf, görünen tek karakter olarak alınır (bileşik emoji, bayrak, şapkalı
  /// harf bölünmez); büyütme Türkçe kuralla: "ilker" → "İ", "ırmak" → "I" (D105).
  String get initials {
    final parts = displayName.trim().split(RegExp(r'\s+'));
    if (parts.isEmpty || parts.first.isEmpty) return '?';
    String first(String s) => _upperTr(s.characters.first);
    if (parts.length == 1) return first(parts.first);
    return first(parts.first) + first(parts.last);
  }

  static String _upperTr(String g) => switch (g) {
        'i' => 'İ',
        'ı' => 'I',
        _ => g.toUpperCase(),
      };

  factory AppUser.fromMap(String uid, Map<String, dynamic> data) => AppUser(
        uid: uid,
        displayName: (data['displayName'] as String?)?.trim().isNotEmpty == true
            ? data['displayName'] as String
            : 'Kullanıcı',
        photoBase64: data['photo'] as String?,
        emoji: data['emoji'] as String?,
        colorValue: (data['color'] as num?)?.toInt(),
      );

  factory AppUser.fromDoc(DocumentSnapshot<Map<String, dynamic>> doc) =>
      AppUser.fromMap(doc.id, doc.data() ?? const {});

  Map<String, dynamic> toMap() => {
        'displayName': displayName,
        'displayNameLower': displayName.toLowerCase(),
        if (photoBase64 != null) 'photo': photoBase64,
        if (emoji != null) 'emoji': emoji,
        if (colorValue != null) 'color': colorValue,
      };

  AppUser copyWith({
    String? displayName,
    String? photoBase64,
    String? emoji,
    int? colorValue,
  }) =>
      AppUser(
        uid: uid,
        displayName: displayName ?? this.displayName,
        photoBase64: photoBase64 ?? this.photoBase64,
        emoji: emoji ?? this.emoji,
        colorValue: colorValue ?? this.colorValue,
      );
}

/// Telefonu karşılaştırılabilir biçime getirir: "+90 555 123 45 67" → "+905551234567".
/// 0 ile başlayan 11 haneli TR numaraları +90'a çevrilir.
String normalizePhone(String raw) {
  var digits = raw.replaceAll(RegExp(r'[^0-9+]'), '');
  if (digits.startsWith('00')) digits = '+${digits.substring(2)}';
  if (!digits.startsWith('+')) {
    if (digits.length == 11 && digits.startsWith('0')) {
      digits = '+90${digits.substring(1)}';
    } else if (digits.length == 10 && digits.startsWith('5')) {
      digits = '+90$digits';
    } else {
      digits = '+$digits';
    }
  }
  return digits;
}
