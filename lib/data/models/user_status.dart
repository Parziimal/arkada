import 'package:cloud_firestore/cloud_firestore.dart';

/// Hazır durumlar. Belgede kimlik (`preset`) saklanır, metin değil: Türkçe
/// kullanan birinin "Kitap okuyorum"u İngilizce kullanan arkadaşına
/// "Reading" diye görünür. Kurallar (firestore.rules) aynı listeyi kabul eder.
enum StatusPreset {
  reading('📖'),
  studying('📚'),
  eating('🍔'),
  coffee('☕'),
  working('💼'),
  sport('🏃'),
  available('🙋'),
  alone('🎧');

  const StatusPreset(this.emoji);

  final String emoji;

  static StatusPreset? byName(Object? name) {
    for (final p in values) {
      if (p.name == name) return p;
    }
    return null;
  }
}

/// `statuses/{uid}`: "ne yapıyorum" durumu (DECISIONS D53).
///
/// Konumumu görebilen arkadaşlar okur. Süre sunucu saatinden hesaplanır:
/// `updatedAt` sunucu zamanıdır, bitiş = updatedAt + hours (telefonun saati
/// yanlışsa bile süre doğru kalır). `expireAt` yalnız Firestore TTL içindir.
class UserStatus {
  const UserStatus({
    required this.uid,
    required this.emoji,
    required this.updatedAt,
    required this.hours,
    this.preset,
    this.text = '',
  });

  /// Kurallarla aynı sınırlar.
  static const maxTextLength = 80;
  static const maxHours = 24;
  static const durations = [1, 3, 8];

  final String uid;
  final String emoji;
  final StatusPreset? preset;

  /// Kendi yazdığı metin (hazır durum seçildiyse boş olabilir).
  final String text;
  final DateTime updatedAt;
  final int hours;

  DateTime get expiresAt => updatedAt.add(Duration(hours: hours));

  bool isActive(DateTime now) => now.isBefore(expiresAt);

  factory UserStatus.fromMap(String uid, Map<String, dynamic> d) {
    final preset = StatusPreset.byName(d['preset']);
    return UserStatus(
      uid: uid,
      emoji: (d['emoji'] as String?)?.trim().isNotEmpty == true
          ? d['emoji'] as String
          : preset?.emoji ?? '💬',
      preset: preset,
      text: (d['text'] as String?) ?? '',
      // Sunucu zamanı yerel yazımda henüz yoksa (bekleyen yazım) şimdi say.
      updatedAt: (d['updatedAt'] as Timestamp?)?.toDate() ?? DateTime.now(),
      hours: ((d['hours'] as num?)?.toInt() ?? 1).clamp(1, maxHours),
    );
  }

  /// Yazılacak alanlar (`updatedAt` sunucu zamanı, `expireAt` TTL).
  static Map<String, dynamic> draft({
    required String emoji,
    StatusPreset? preset,
    String text = '',
    required int hours,
    DateTime? now,
  }) {
    final trimmed = text.trim();
    final h = hours.clamp(1, maxHours);
    return {
      'emoji': emoji,
      'preset': ?preset?.name,
      if (trimmed.isNotEmpty)
        'text': trimmed.length > maxTextLength
            ? trimmed.substring(0, maxTextLength)
            : trimmed,
      'hours': h,
      'updatedAt': FieldValue.serverTimestamp(),
      // TTL biraz geç silsin: saat farkı yüzünden erken gitmesin.
      'expireAt': Timestamp.fromDate(
        (now ?? DateTime.now()).add(Duration(hours: h + 1)),
      ),
    };
  }
}
