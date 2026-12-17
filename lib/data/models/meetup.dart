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

  /// Zaman sunucu saatiyle yazılır (kurallar da bunu ister): telefon saati
  /// yanlışsa bilgi "eski" görünmesin, 10 dakikalık tazelik eşiği şaşmasın.
  /// [updatedAt] yalnız yerelde, ne zaman yeniden yazılacağına karar vermek
  /// için kullanılır ([worthPublishingAfter]).
  Map<String, dynamic> toMap() => {
        'distanceM': distanceM,
        'etaS': etaS,
        'updatedAt': FieldValue.serverTimestamp(),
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

/// Buluşma detayındaki sıralamada bir katılımcının yeri (D67).
enum StandingKind {
  /// Noktaya vardı (varış zamanı belli).
  arrived,

  /// Yolda; son 10 dakikada mesafe/ETA yayınlamış.
  enRoute,

  /// Kabul etti ama güncel bilgisi yok (ekranı kapalı, hayalet mod…).
  noInfo,
  invited,
  declined,
}

class Standing {
  const Standing({
    required this.uid,
    required this.kind,
    this.place,
    this.arrivedAt,
    this.behind,
    this.progress,
  });

  final String uid;
  final StandingKind kind;

  /// Varış sırası (1'den başlar); sadece varanlarda.
  final int? place;
  final DateTime? arrivedAt;

  /// İlk varandan ne kadar sonra geldi (ilk varan için sıfır).
  final Duration? behind;

  /// Yoldaysa son yayınlanan mesafe/ETA.
  final MeetupProgress? progress;
}

/// `meetups/{id}` — buluşma noktası.
class Meetup {
  /// firestore.rules ile aynı sınır (title 1–80).
  static const maxTitleLength = 80;

  /// Noktaya bu kadar (kuş uçuşu) yaklaşan "vardı" sayılır ve varış zamanı
  /// bir kez kaydedilir (D67). GPS sapması ve park yeri için navigasyondaki
  /// 30 m'den geniş.
  static const arrivalRadiusM = 75.0;

  /// Bundan eski mesafe/ETA "yolda" sayılmaz (ekranı kapatmış olabilir).
  static const progressFreshFor = Duration(minutes: 10);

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
    this.arrivals = const {},
    this.race = false,
    this.createdAt,
    this.startsAt,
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

  /// Noktaya varış zamanları (sunucu saati, bir kez yazılır; D67).
  final Map<String, DateTime> arrivals;

  /// Yarış modu: katılımcılar varış sırasına göre sıralanır, yoldakiler
  /// mesafe/ETA'larını uygulama arka plandayken de yayınlar (D67).
  final bool race;

  /// İleri saatli buluşmanın başlangıcı (D153); `null` ise oluşturulunca
  /// başladı. Sonradan değişmez.
  final DateTime? startsAt;

  /// Başlangıcı henüz gelmemiş mi.
  bool upcoming(DateTime now) => startsAt != null && startsAt!.isAfter(now);

  /// Pin haritada görünmeli mi (aktif ve süresi dolmamış).
  bool isLive(DateTime now) => active && expiresAt.isAfter(now);

  ParticipantStatus statusOf(String uid) =>
      uid == ownerId ? ParticipantStatus.accepted : (participants[uid] ?? ParticipantStatus.invited);

  List<String> get acceptedUids => invitees
      .where((u) => statusOf(u) == ParticipantStatus.accepted)
      .toList();

  /// Varış zamanı: kayıtlı varış, yoksa "vardı" diye yayınlanmış son ilerleme.
  DateTime? arrivedAt(String uid) {
    final a = arrivals[uid];
    if (a != null) return a;
    final p = progress[uid];
    return p != null && p.arrived ? p.updatedAt : null;
  }

  /// Katılımcıların sırası: önce varanlar (varış sırasına göre), sonra
  /// yoldakiler (tahmini varışa göre), sonra bilgisi olmayanlar, davetliler
  /// ve gelmeyenler (D67). [mine] benim canlı konumumdan hesaplanan ilerleme
  /// (yayınlanmış olandan daha güncel).
  List<Standing> standings(DateTime now, {String? me, MeetupProgress? mine}) {
    final arrived = <(String, DateTime)>[];
    final enRoute = <(String, MeetupProgress)>[];
    final rest = <String, StandingKind>{};
    for (final uid in invitees) {
      final status = statusOf(uid);
      if (status != ParticipantStatus.accepted) {
        rest[uid] = status == ParticipantStatus.declined
            ? StandingKind.declined
            : StandingKind.invited;
        continue;
      }
      final at = arrivedAt(uid);
      if (at != null) {
        arrived.add((uid, at));
        continue;
      }
      final p = uid == me && mine != null ? mine : progress[uid];
      if (p != null && now.difference(p.updatedAt) < progressFreshFor) {
        enRoute.add((uid, p));
      } else {
        rest[uid] = StandingKind.noInfo;
      }
    }
    arrived.sort((a, b) {
      final c = a.$2.compareTo(b.$2);
      return c != 0 ? c : a.$1.compareTo(b.$1);
    });
    enRoute.sort((a, b) {
      final c = a.$2.etaS.compareTo(b.$2.etaS);
      return c != 0 ? c : a.$2.distanceM.compareTo(b.$2.distanceM);
    });
    final first = arrived.isEmpty ? null : arrived.first.$2;
    return [
      for (final (i, (uid, at)) in arrived.indexed)
        Standing(
          uid: uid,
          kind: StandingKind.arrived,
          place: i + 1,
          arrivedAt: at,
          behind: at.difference(first!),
        ),
      for (final (uid, p) in enRoute)
        Standing(uid: uid, kind: StandingKind.enRoute, progress: p),
      for (final kind in [StandingKind.noInfo, StandingKind.invited, StandingKind.declined])
        for (final e in rest.entries)
          if (e.value == kind) Standing(uid: e.key, kind: kind),
    ];
  }

  factory Meetup.fromDoc(DocumentSnapshot<Map<String, dynamic>> doc) {
    final d = doc.data() ?? const {};
    final parts = (d['participants'] as Map<String, dynamic>? ?? const {})
        .map((k, v) => MapEntry(k, ParticipantStatus.parse(v)));
    final prog = (d['progress'] as Map<String, dynamic>? ?? const {}).map(
      (k, v) => MapEntry(k, MeetupProgress.fromMap(v as Map<String, dynamic>)),
    );
    final arrivals = <String, DateTime>{
      for (final e in (d['arrivals'] as Map<String, dynamic>? ?? const {}).entries)
        // Sunucu zamanı henüz çözülmemiş yerel yazımda null gelir.
        if (e.value is Timestamp) e.key: (e.value as Timestamp).toDate(),
    };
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
      arrivals: arrivals,
      race: d['race'] as bool? ?? false,
      startsAt: (d['startsAt'] as Timestamp?)?.toDate(),
    );
  }
}
