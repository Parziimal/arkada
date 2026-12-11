import 'package:cloud_firestore/cloud_firestore.dart';

import 'user_status.dart';

/// `statuses/{owner}/replies/{from}`: arkadaşın "🙋 Müsaitim" durumuna verilen
/// hızlı yanıt, "Geliyorum 👋" (DECISIONS D65).
///
/// Yanıt belli bir duruma bağlıdır ([statusAt] = durumun sunucu zamanı):
/// sahibi yeni bir durum koyunca eski yanıtlar sayılmaz. Kurallar da aynı
/// eşitliği ister.
class StatusReply {
  const StatusReply({
    required this.from,
    required this.statusAt,
    required this.createdAt,
  });

  /// Şimdilik tek tür; kurallar başka bir değeri kabul etmez.
  static const coming = 'coming';

  /// Yanıtlayanın uid'si (belge kimliği).
  final String from;
  final DateTime statusAt;
  final DateTime createdAt;

  /// Bu yanıt [status] için mi (sahibi o arada yeni durum koymadıysa)?
  bool answers(UserStatus status) => statusAt == status.updatedAt;

  factory StatusReply.fromMap(String from, Map<String, dynamic> d) => StatusReply(
        from: from,
        statusAt: (d['statusAt'] as Timestamp?)?.toDate() ?? DateTime(0),
        // Sunucu zamanı yerel yazımda henüz yoksa (bekleyen yazım) şimdi say.
        createdAt: (d['createdAt'] as Timestamp?)?.toDate() ?? DateTime.now(),
      );

  /// Yazılacak alanlar. `expireAt` yalnız Firestore TTL içindir: durum
  /// bittikten bir saat sonra yanıt da kendiliğinden silinir.
  static Map<String, dynamic> draft(UserStatus status) => {
        'kind': coming,
        'statusAt': Timestamp.fromDate(status.updatedAt),
        'createdAt': FieldValue.serverTimestamp(),
        'expireAt': Timestamp.fromDate(status.expiresAt.add(const Duration(hours: 1))),
      };
}
