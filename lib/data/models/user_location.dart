import 'package:cloud_firestore/cloud_firestore.dart' hide GeoPoint;

import '../../core/geo/approx_grid.dart';
import '../../core/geo/geo.dart';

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
      };
}
