import 'package:cloud_firestore/cloud_firestore.dart';

import 'user_status.dart';

/// `statuses/{owner}/replies/{from}`: arkadaşın durumuna verilen hızlı yanıt.
/// "🙋 Müsaitim" durumuna "Geliyorum 👋" (DECISIONS D65), öbür durumlara
/// "Ben de ☕" (D118).
///
/// Yanıt belli bir duruma bağlıdır ([statusAt] = durumun sunucu zamanı):
/// sahibi yeni bir durum koyunca eski yanıtlar sayılmaz. Kurallar da aynı
/// eşitliği ister.
class StatusReply {
  const StatusReply({
    required this.from,
    required this.statusAt,
    required this.createdAt,
    this.kind = coming,
  });

  /// "Geliyorum 👋": yalnız "🙋 Müsaitim" durumuna.
  static const coming = 'coming';

  /// "Ben de": "Müsaitim" ve "🎧 Yalnız kalmak istiyorum" dışındaki durumlara.
  static const meToo = 'metoo';

  /// [status]'a verilebilecek yanıtın türü; yanıt verilemezse `null`.
  /// Kurallar aynı eşlemeyi ister (`firestore.rules`, statuses/replies).
  static String? kindFor(UserStatus status) => switch (status.preset) {
        StatusPreset.available => coming,
        // Yalnız kalmak isteyene tepki gönderilmez.
        StatusPreset.alone => null,
        _ => meToo,
      };

  /// Yanıtlayanın uid'si (belge kimliği).
  final String from;
  final String kind;
  final DateTime statusAt;
  final DateTime createdAt;

  /// Bu yanıt [status] için mi (sahibi o arada yeni durum koymadıysa)?
  bool answers(UserStatus status) => statusAt == status.updatedAt;

  factory StatusReply.fromMap(String from, Map<String, dynamic> d) => StatusReply(
        from: from,
        kind: d['kind'] == meToo ? meToo : coming,
        statusAt: (d['statusAt'] as Timestamp?)?.toDate() ?? DateTime(0),
        // Sunucu zamanı yerel yazımda henüz yoksa (bekleyen yazım) şimdi say.
        createdAt: (d['createdAt'] as Timestamp?)?.toDate() ?? DateTime.now(),
      );

  /// Yazılacak alanlar. `expireAt` yalnız Firestore TTL içindir: durum
  /// bittikten bir saat sonra yanıt da kendiliğinden silinir. Yanıt
  /// verilemeyen durum için ([kindFor] `null`) çağrılmaz.
  static Map<String, dynamic> draft(UserStatus status) => {
        'kind': kindFor(status) ?? coming,
        'statusAt': Timestamp.fromDate(status.updatedAt),
        'createdAt': FieldValue.serverTimestamp(),
        'expireAt': Timestamp.fromDate(status.expiresAt.add(const Duration(hours: 1))),
      };
}
