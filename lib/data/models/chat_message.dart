import 'package:cloud_firestore/cloud_firestore.dart';

import 'meetup.dart';

/// `meetups/{id}/messages/{mid}`: buluşma sohbetinde bir mesaj (DECISIONS D122).
class ChatMessage {
  const ChatMessage({
    required this.id,
    required this.from,
    required this.name,
    required this.text,
    required this.createdAt,
  });

  /// Kurallarla aynı sınır.
  static const maxLength = 500;

  /// Mesajlar buluşmayla birlikte, bittikten bir gün sonra Firestore TTL ile
  /// silinir ([Meetup.ttlAfterEnd]). Buluşma silinince sohbet zaten okunamaz
  /// (kurallar buluşmanın davetli listesine bakar); daha uzun tutmanın anlamı yok.
  static const keepAfterMeetup = Meetup.ttlAfterEnd;

  final String id;
  final String from;

  /// Gönderenin adı (yazıldığı anki). Katılımcılar birbirinin arkadaşı
  /// olmayabilir; profili okuyamazlar.
  final String name;
  final String text;
  final DateTime createdAt;

  factory ChatMessage.fromDoc(String id, Map<String, dynamic> d) => ChatMessage(
        id: id,
        from: d['from'] as String? ?? '',
        name: d['name'] as String? ?? '',
        text: d['text'] as String? ?? '',
        // Bekleyen yazımda sunucu zamanı henüz yok: şimdi say (en sona düşer).
        createdAt: (d['createdAt'] as Timestamp?)?.toDate() ?? DateTime.now(),
      );

  static Map<String, dynamic> draft({
    required String from,
    required String name,
    required String text,
    required DateTime meetupExpiresAt,
  }) =>
      {
        'from': from,
        'name': name.length > 60 ? name.substring(0, 60) : name,
        'text': text,
        'createdAt': FieldValue.serverTimestamp(),
        'expireAt': Timestamp.fromDate(meetupExpiresAt.add(keepAfterMeetup)),
      };
}
