import 'package:cloud_firestore/cloud_firestore.dart' hide GeoPoint;

import '../../core/device/battery.dart';
import '../../core/geo/approx_grid.dart';
import '../../core/geo/geo.dart';
import 'my_place.dart';

/// `locations/{uid}` — sadece onaylı (ve paylaşım açık) arkadaşlar okuyabilir.
class UserLocation {
  const UserLocation({
    required this.uid,
    required this.point,
    required this.updatedAt,
    this.accuracyM = 0,
    this.heading = 0,
    this.speedMps = 0,
    this.approximate = false,
    this.place,
    this.battery,
    this.mocked = false,
  });

  final String uid;
  final GeoPoint point;
  final DateTime updatedAt;
  final double accuracyM;
  final double heading;
  final double speedMps;

  /// Yalnız semt (D110): [point] ~1 km'lik hücrenin merkezi, [accuracyM]
  /// haritadaki dairenin yarıçapı. Hız ve yön yoktur.
  final bool approximate;

  /// Sahibi kendi yerlerinden birindeyse hangisi (D111): "🏠 evde". Yerin
  /// koordinatı paylaşılmaz; yalnız semt görenlere bu da gitmez.
  final PlaceKind? place;

  /// Sahibi pil durumunu paylaşıyorsa (D116, varsayılan kapalı); %5'e
  /// yuvarlanmış. Yalnız semt görenlere gitmez.
  final BatteryReading? battery;

  /// Sahibinin telefonu konumu sahte konum uygulamasından aldı (D133):
  /// kartında "konum doğrulanamadı". Belgeye yalnız doğruysa yazılır.
  final bool mocked;

  /// Pil azaldı ve şarjda değil: haritada 🔋 rozeti.
  bool get lowBattery {
    final b = battery;
    return b != null && !b.charging && b.level <= lowBatteryLevel;
  }

  /// Çok eskiyse arayüzde "x dk önce" gösterilir.
  Duration age(DateTime now) => now.difference(updatedAt);

  factory UserLocation.fromMap(String uid, Map<String, dynamic> d) =>
      UserLocation(
        uid: uid,
        point: GeoPoint(
          (d['lat'] as num).toDouble(),
          (d['lng'] as num).toDouble(),
        ),
        updatedAt: (d['updatedAt'] as Timestamp?)?.toDate() ?? DateTime.now(),
        accuracyM: (d['accuracy'] as num?)?.toDouble() ?? 0,
        heading: (d['heading'] as num?)?.toDouble() ?? 0,
        speedMps: (d['speed'] as num?)?.toDouble() ?? 0,
        place: PlaceKind.parse(d['place']),
        battery: switch (d['battery']) {
          final num level when level >= 0 && level <= 100 =>
            BatteryReading(level: level.toInt(), charging: d['charging'] == true),
          _ => null,
        },
        mocked: d['mock'] == true,
      );

  /// `approxLocations/{uid}`: yalnız hücre merkezi ve zaman.
  factory UserLocation.approxFromMap(String uid, Map<String, dynamic> d) =>
      UserLocation(
        uid: uid,
        point: GeoPoint(
          (d['lat'] as num).toDouble(),
          (d['lng'] as num).toDouble(),
        ),
        updatedAt: (d['updatedAt'] as Timestamp?)?.toDate() ?? DateTime.now(),
        accuracyM: ApproxGrid.displayRadiusM,
        approximate: true,
      );

  Map<String, dynamic> toMap() => {
        'lat': point.lat,
        'lng': point.lng,
        'accuracy': accuracyM,
        'heading': heading,
        'speed': speedMps,
        'updatedAt': Timestamp.fromDate(updatedAt),
        if (place != null) 'place': place!.name,
        if (battery case final b?) ...{'battery': b.level, 'charging': b.charging},
        if (mocked) 'mock': true,
      };
}
