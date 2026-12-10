import 'package:cloud_firestore/cloud_firestore.dart' hide GeoPoint;

import '../../core/geo/geo.dart';

enum ParticipantStatus {
  invited,
  accepted,
  declined;

  static ParticipantStatus parse(Object? v) => switch (v) {
        'accepted' => ParticipantStatus.accepted,
        'declined' => ParticipantStatus.declined,
        _ => ParticipantStatus.invited,
      };
}

class MeetupProgress {
  const MeetupProgress({
    required this.distanceM,
    required this.etaS,
    required this.updatedAt,
    this.arrived = false,
  });

  final double distanceM;
  final double etaS;
  final DateTime updatedAt;
  final bool arrived;

  factory MeetupProgress.fromMap(Map<String, dynamic> d) => MeetupProgress(
        distanceM: (d['distanceM'] as num?)?.toDouble() ?? 0,
        etaS: (d['etaS'] as num?)?.toDouble() ?? 0,
        updatedAt: (d['updatedAt'] as Timestamp?)?.toDate() ?? DateTime.now(),
        arrived: d['arrived'] as bool? ?? false,
      );

  Map<String, dynamic> toMap() => {
        'distanceM': distanceM,
        'etaS': etaS,
        'updatedAt': Timestamp.fromDate(updatedAt),
        'arrived': arrived,
      };

  /// Bunu yazmaya değer mi? Her yazım buluşmadaki herkese bir güncelleme
  /// (okuma) olarak gider; yerinde beklerken 30 sn'de bir aynı sayıyı yazmak
  /// gereksiz (D60). Ekranda yuvarlanmış gösterildiği için küçük farklar
  /// görünmez.
  bool worthPublishingAfter(MeetupProgress? previous) {
    if (previous == null || arrived != previous.arrived) return true;
    if ((distanceM - previous.distanceM).abs() >= 25) return true;
    if ((etaS - previous.etaS).abs() >= 60) return true;
    return updatedAt.difference(previous.updatedAt) >= const Duration(minutes: 5);
  }
}

/// `meetups/{id}` — buluşma noktası.
class Meetup {
  /// firestore.rules ile aynı sınır (title 1–80).
  static const maxTitleLength = 80;

  /// Bitmiş buluşma bu süre sonra kendiliğinden silinir (TTL, D44).
  static const ttlAfterEnd = Duration(days: 1);

  const Meetup({
    required this.id,
    required this.ownerId,
    required this.ownerName,
    required this.title,
    required this.point,
    required this.expiresAt,
    required this.active,
    required this.invitees,
    required this.participants,
    this.progress = const {},
    this.createdAt,
  });

  final String id;
  final String ownerId;
  final String ownerName;
  final String title;
  final GeoPoint point;
  final DateTime? createdAt;
  final DateTime expiresAt;
  final bool active;

  /// Sahibi dahil tüm davetliler (sorgu için `array-contains`).
  final List<String> invitees;
  final Map<String, ParticipantStatus> participants;
  final Map<String, MeetupProgress> progress;

  /// Pin haritada görünmeli mi (aktif ve süresi dolmamış).
  bool isLive(DateTime now) => active && expiresAt.isAfter(now);

  ParticipantStatus statusOf(String uid) =>
      uid == ownerId ? ParticipantStatus.accepted : (participants[uid] ?? ParticipantStatus.invited);

  List<String> get acceptedUids => invitees
      .where((u) => statusOf(u) == ParticipantStatus.accepted)
      .toList();

  factory Meetup.fromDoc(DocumentSnapshot<Map<String, dynamic>> doc) {
    final d = doc.data() ?? const {};
    final parts = (d['participants'] as Map<String, dynamic>? ?? const {})
        .map((k, v) => MapEntry(k, ParticipantStatus.parse(v)));
    final prog = (d['progress'] as Map<String, dynamic>? ?? const {}).map(
      (k, v) => MapEntry(k, MeetupProgress.fromMap(v as Map<String, dynamic>)),
    );
    return Meetup(
      id: doc.id,
      ownerId: d['ownerId'] as String,
      ownerName: d['ownerName'] as String? ?? '',
      title: d['title'] as String? ?? '',
      point: GeoPoint(
        (d['lat'] as num).toDouble(),
        (d['lng'] as num).toDouble(),
      ),
      createdAt: (d['createdAt'] as Timestamp?)?.toDate(),
      expiresAt: (d['expiresAt'] as Timestamp).toDate(),
      active: d['active'] as bool? ?? true,
      invitees: (d['invitees'] as List<dynamic>? ?? const []).cast<String>(),
      participants: parts,
      progress: prog,
    );
  }
}
