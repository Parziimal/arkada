import 'package:cloud_firestore/cloud_firestore.dart';

/// `users/{to}/pokes/{from}`: arkadaşın gönderdiği hızlı tepki, "Dürt"
/// (GELISTIRME_PLANI §5.6, DECISIONS D109).
///
/// Kişi başına tek belge (kimliği gönderenin uid'si): yeniden göndermek
/// öncekinin üstüne yazar. Metin, konum ya da ad yok; ad, alıcının zaten
/// okuyabildiği arkadaş profilinden gelir.
class Poke {
  const Poke({required this.from, required this.emoji, required this.createdAt});

  /// Gönderilebilen tepkiler. Kurallar başka bir değeri kabul etmez.
  static const emojis = ['👋', '❤️', '😂', '🔥', '🤗'];

  /// Aynı kişiye iki tepki arası en az bu kadar (kurallar da ister).
  static const cooldown = Duration(seconds: 10);

  /// Firestore TTL bu süre sonra siler.
  static const lifetime = Duration(days: 1);

  /// Gönderenin uid'si (belge kimliği).
  final String from;
  final String emoji;
  final DateTime createdAt;

  factory Poke.fromMap(String from, Map<String, dynamic> d) => Poke(
        from: from,
        emoji: d['emoji'] as String? ?? '👋',
        // Sunucu zamanı yerel yazımda henüz yoksa (bekleyen yazım) şimdi say.
        createdAt: (d['createdAt'] as Timestamp?)?.toDate() ?? DateTime.now(),
      );

  /// Yazılacak alanlar. `expireAt` yalnız Firestore TTL içindir.
  static Map<String, dynamic> draft(String emoji, {DateTime? now}) => {
        'emoji': emoji,
        'createdAt': FieldValue.serverTimestamp(),
        'expireAt': Timestamp.fromDate((now ?? DateTime.now()).add(lifetime)),
      };
}
