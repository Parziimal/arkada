import 'dart:convert';
import 'dart:math' as math;

import '../core/device/battery.dart';
import '../core/geo/geo.dart';

/// `assets/seed/seed_data.json` modelleri.
class SeedData {
  SeedData({
    required this.center,
    required this.password,
    required this.meUid,
    required this.users,
    required this.friendships,
    required this.hidden,
    required this.requests,
    required this.meetups,
    this.statuses = const [],
    this.chats = const [],
  });

  final GeoPoint center;
  final String password;
  final String meUid;
  final List<SeedUser> users;
  final List<(String, String)> friendships;
  final List<(String, String)> hidden;
  final List<(String, String)> requests;
  final List<SeedMeetup> meetups;
  final List<SeedStatus> statuses;

  /// Birebir sohbet örnekleri (D130).
  final List<SeedChat> chats;

  SeedUser user(String uid) => users.firstWhere((u) => u.uid == uid);

  factory SeedData.parse(String source) {
    final j = jsonDecode(source) as Map<String, dynamic>;
    (String, String) pair(dynamic p) =>
        ((p as List<dynamic>)[0] as String, p[1] as String);
    final c = j['center'] as Map<String, dynamic>;
    return SeedData(
      center: GeoPoint((c['lat'] as num).toDouble(), (c['lng'] as num).toDouble()),
      password: j['password'] as String,
      meUid: j['me'] as String,
      users: (j['users'] as List<dynamic>)
          .map((u) => SeedUser.fromJson(u as Map<String, dynamic>))
          .toList(),
      friendships: (j['friendships'] as List<dynamic>).map(pair).toList(),
      hidden: (j['hidden'] as List<dynamic>? ?? const []).map(pair).toList(),
      requests: (j['requests'] as List<dynamic>? ?? const []).map(pair).toList(),
      meetups: (j['meetups'] as List<dynamic>? ?? const [])
          .map((m) => SeedMeetup.fromJson(m as Map<String, dynamic>))
          .toList(),
      statuses: (j['statuses'] as List<dynamic>? ?? const [])
          .map((m) => SeedStatus.fromJson(m as Map<String, dynamic>))
          .toList(),
      chats: (j['chats'] as List<dynamic>? ?? const [])
          .map((m) => SeedChat.fromJson(m as Map<String, dynamic>))
          .toList(),
    );
  }
}

/// İki arkadaşın örnek sohbeti (D130).
class SeedChat {
  const SeedChat({required this.a, required this.b, required this.messages});

  final String a;
  final String b;

  /// (gönderen, metin, kaç dk önce), eskiden yeniye.
  final List<(String, String, int)> messages;

  factory SeedChat.fromJson(Map<String, dynamic> j) {
    final w = (j['with'] as List<dynamic>).cast<String>();
    return SeedChat(
      a: w[0],
      b: w[1],
      messages: [
        for (final m in (j['messages'] as List<dynamic>? ?? const []))
          (
            (m as Map<String, dynamic>)['from'] as String,
            m['text'] as String,
            (m['minutesAgo'] as num?)?.toInt() ?? 0,
          ),
      ],
    );
  }
}

/// Botun "ne yapıyorum" durumu (D53).
class SeedStatus {
  const SeedStatus({required this.uid, this.preset, this.text = '', this.hours = 1});

  final String uid;
  final String? preset;
  final String text;
  final int hours;

  factory SeedStatus.fromJson(Map<String, dynamic> j) => SeedStatus(
        uid: j['uid'] as String,
        preset: j['preset'] as String?,
        text: j['text'] as String? ?? '',
        hours: (j['hours'] as num?)?.toInt() ?? 1,
      );
}

class SeedUser {
  SeedUser({
    required this.uid,
    required this.name,
    required this.email,
    required this.phone,
    required this.emoji,
    required this.color,
    required this.movement,
    this.ghost = false,
    this.battery,
  });

  final String uid;
  final String name;
  final String email;
  final String phone;
  final String emoji;
  final int color;
  final bool ghost;
  final Movement movement;

  /// Paylaşılan pil durumu (D116), yoksa null.
  final BatteryReading? battery;

  factory SeedUser.fromJson(Map<String, dynamic> j) => SeedUser(
        uid: j['uid'] as String,
        name: j['name'] as String,
        email: j['email'] as String,
        phone: j['phone'] as String,
        emoji: j['emoji'] as String? ?? '🙂',
        color: parseHexColor(j['color'] as String? ?? '#FFB5A7'),
        ghost: j['ghost'] as bool? ?? false,
        battery: switch (j['battery']) {
          final num level => BatteryReading(level: level.toInt(), charging: j['charging'] == true),
          _ => null,
        },
        movement: Movement.fromJson(
          j['movement'] as Map<String, dynamic>? ?? const {'type': 'stationary'},
        ),
      );
}

int parseHexColor(String hex) {
  final h = hex.replaceFirst('#', '');
  return int.parse(h.length == 6 ? 'FF$h' : h, radix: 16);
}

/// Sahte arkadaşın hareket deseni. Konumlar merkeze göre metre ofsetleri.
class Movement {
  Movement({
    required this.type,
    this.offset = const (0.0, 0.0),
    this.radiusM = 0,
    this.periodS = 600,
    this.from = const (0.0, 0.0),
    this.to = const (0.0, 0.0),
  });

  final String type; // stationary | circle | line
  final (double, double) offset;
  final double radiusM;
  final double periodS;
  final (double, double) from;
  final (double, double) to;

  static (double, double) _xy(dynamic v) => v == null
      ? (0.0, 0.0)
      : (((v as List<dynamic>)[0] as num).toDouble(), (v[1] as num).toDouble());

  factory Movement.fromJson(Map<String, dynamic> j) => Movement(
        type: j['type'] as String? ?? 'stationary',
        offset: _xy(j['offset']),
        radiusM: (j['radiusM'] as num?)?.toDouble() ?? 0,
        periodS: (j['periodS'] as num?)?.toDouble() ?? 600,
        from: _xy(j['from']),
        to: _xy(j['to']),
      );

  /// t saniyedeki (doğu, kuzey) ofseti ve anlık hız (m/s).
  ({double east, double north, double speed, double heading}) at(double t) {
    switch (type) {
      case 'circle':
        final w = 2 * math.pi / periodS;
        final a = w * t;
        return (
          east: offset.$1 + radiusM * math.cos(a),
          north: offset.$2 + radiusM * math.sin(a),
          speed: radiusM * w,
          heading: (90 - (a * 180 / math.pi + 90)) % 360,
        );
      case 'line':
        // İleri-geri (ping-pong).
        final phase = (t % periodS) / periodS; // 0..1
        final f = phase < 0.5 ? phase * 2 : 2 - phase * 2;
        final dx = to.$1 - from.$1;
        final dy = to.$2 - from.$2;
        final len = math.sqrt(dx * dx + dy * dy);
        final heading = (math.atan2(dx, dy) * 180 / math.pi + 360) % 360;
        return (
          east: from.$1 + dx * f,
          north: from.$2 + dy * f,
          speed: 2 * len / periodS,
          heading: phase < 0.5 ? heading : (heading + 180) % 360,
        );
      default:
        return (east: offset.$1, north: offset.$2, speed: 0, heading: 0);
    }
  }

  GeoPoint positionAt(GeoPoint center, double t) {
    final p = at(t);
    return offsetMeters(center, p.east, p.north);
  }
}


class SeedMeetup {
  SeedMeetup({
    required this.id,
    required this.owner,
    required this.title,
    required this.offset,
    required this.hours,
    required this.invitees,
    required this.accepted,
    this.messages = const [],
  });

  final String id;
  final String owner;
  final String title;
  final (double, double) offset;
  final double hours;
  final List<String> invitees;
  final List<String> accepted;

  /// Buluşma sohbetindeki örnek mesajlar (D122): (gönderen, metin, kaç dk önce).
  final List<(String, String, int)> messages;

  factory SeedMeetup.fromJson(Map<String, dynamic> j) => SeedMeetup(
        id: j['id'] as String,
        owner: j['owner'] as String,
        title: j['title'] as String,
        offset: Movement._xy(j['offset']),
        hours: (j['hours'] as num?)?.toDouble() ?? 2,
        invitees: (j['invitees'] as List<dynamic>).cast<String>(),
        accepted: (j['accepted'] as List<dynamic>? ?? const []).cast<String>(),
        messages: [
          for (final m in (j['messages'] as List<dynamic>? ?? const []))
            (
              (m as Map<String, dynamic>)['from'] as String,
              m['text'] as String,
              (m['minutesAgo'] as num?)?.toInt() ?? 0,
            ),
        ],
      );
}
