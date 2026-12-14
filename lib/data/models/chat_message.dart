import 'package:cloud_firestore/cloud_firestore.dart' hide GeoPoint;

import '../../core/geo/geo.dart';
import 'meetup.dart';

/// Sohbette bir mesaj: buluşma sohbeti `meetups/{id}/messages/{mid}`
/// (DECISIONS D122) ya da iki arkadaşın sohbeti `chats/{a~b}/messages/{mid}`
/// (D130).
class ChatMessage {
  const ChatMessage({
    required this.id,
    required this.from,
    required this.name,
    required this.text,
    required this.createdAt,
    this.at,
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

  /// Konum kartı (D127): gönderenin o anki konumu; düz mesajda null.
  final GeoPoint? at;

  factory ChatMessage.fromDoc(String id, Map<String, dynamic> d) => ChatMessage(
        id: id,
        from: d['from'] as String? ?? '',
        name: d['name'] as String? ?? '',
        text: d['text'] as String? ?? '',
        // Bekleyen yazımda sunucu zamanı henüz yok: şimdi say (en sona düşer).
        createdAt: (d['createdAt'] as Timestamp?)?.toDate() ?? DateTime.now(),
        at: switch ((d['lat'], d['lng'])) {
          (final num lat, final num lng) => GeoPoint(lat.toDouble(), lng.toDouble()),
          _ => null,
        },
      );

  /// Birebir sohbette mesajlar 7 gün sonra Firestore TTL ile silinir (D130).
  static const keepDirect = Duration(days: 7);

  /// Konum kartında ~1 m'lik çözünürlük yeter (5 ondalık).
  static double _round(double v) => (v * 1e5).round() / 1e5;

  static Map<String, dynamic> draft({
    required String from,
    required String name,
    required String text,
    required DateTime meetupExpiresAt,
    GeoPoint? at,
  }) =>
      {
        'from': from,
        'name': name.length > 60 ? name.substring(0, 60) : name,
        'text': text,
        if (at != null) ...{'lat': _round(at.lat), 'lng': _round(at.lng)},
        'createdAt': FieldValue.serverTimestamp(),
        'expireAt': Timestamp.fromDate(meetupExpiresAt.add(keepAfterMeetup)),
      };

  /// Birebir sohbet mesajı (D130): alıcı ([to]) kurallarda yoldaki ikinci
  /// kişiyle karşılaştırılır.
  static Map<String, dynamic> directDraft({
    required String from,
    required String to,
    required String name,
    required String text,
    GeoPoint? at,
  }) =>
      {
        'from': from,
        'to': to,
        'name': name.length > 60 ? name.substring(0, 60) : name,
        'text': text,
        if (at != null) ...{'lat': _round(at.lat), 'lng': _round(at.lng)},
        'createdAt': FieldValue.serverTimestamp(),
        'expireAt': Timestamp.fromDate(DateTime.now().add(keepDirect)),
      };
}
