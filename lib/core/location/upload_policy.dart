import 'dart:math' as math;

import '../geo/geo.dart';

/// Pil dostu konum yükleme politikası (saf, test edilebilir).
///
/// - Hareket varken: ~15 sn veya 25 m'de bir yükle (araçta 10 sn / 50 m).
/// - 2 dakikadan uzun süredir hareketsizse: sadece 10 dakikada bir "buradayım"
///   yükle (konum 15 dakikada soluklaşır, D59).
/// - "Hareketsiz" sayılma yarıçapı konumun doğruluğuna göre büyür: bina içinde
///   GPS 20–60 m oynar, sabit yarıçapla telefon masada dururken bile "yürüyor"
///   sanılıp 15 sn'de bir yüklüyordu (D59).
/// - Ani büyük sıçrama (>200 m) her zaman hemen yüklenir.
class UploadPolicy {
  const UploadPolicy({
    this.movingInterval = const Duration(seconds: 15),
    this.drivingInterval = const Duration(seconds: 10),
    this.stationaryInterval = const Duration(minutes: 10),
    this.stationaryAfter = const Duration(minutes: 2),
    this.movingMinDistanceM = 25,
    this.drivingMinDistanceM = 50,
    this.stationarySpeedMps = 0.5,
    this.stationaryRadiusM = 30,
    this.maxJitterRadiusM = 100,
    this.jumpDistanceM = 200,
  });

  final Duration movingInterval;
  final Duration drivingInterval;
  final Duration stationaryInterval;
  final Duration stationaryAfter;
  final double movingMinDistanceM;
  final double drivingMinDistanceM;
  final double stationarySpeedMps;
  final double stationaryRadiusM;

  /// Doğruluğa göre büyüyen hareketsizlik yarıçapının üst sınırı: doğruluğu
  /// çok kötü (ör. 500 m'lik baz istasyonu) örnekler yürüyüşü gizlemesin.
  final double maxJitterRadiusM;
  final double jumpDistanceM;

  /// Sürüş hızı eşiği (~18 km/s).
  static const double drivingSpeedMps = 5;

  bool shouldUpload({
    required LocationSample sample,
    required LocationSample? lastUploaded,
    required DateTime? stationarySince,
  }) {
    if (lastUploaded == null) return true;
    final elapsed = sample.time.difference(lastUploaded.time);
    final moved = haversineMeters(sample.point, lastUploaded.point);
    if (moved >= jumpDistanceM) return true;

    final stationary = stationarySince != null &&
        sample.time.difference(stationarySince) >= stationaryAfter;
    if (stationary) return elapsed >= stationaryInterval;

    final driving = sample.speedMps >= drivingSpeedMps;
    final interval = driving ? drivingInterval : movingInterval;
    final minDist = driving ? drivingMinDistanceM : movingMinDistanceM;
    // Zaman dolduysa ya da yeterince yol alındıysa (ama çok sık değil) yükle.
    if (elapsed >= interval) return true;
    return moved >= minDist && elapsed >= const Duration(seconds: 5);
  }

  /// Hareketsizlik başlangıcını günceller.
  DateTime? updateStationarySince({
    required LocationSample sample,
    required LocationSample? anchor,
    required DateTime? stationarySince,
  }) {
    final slow = sample.speedMps < stationarySpeedMps;
    final near = anchor == null ||
        haversineMeters(sample.point, anchor.point) < stationaryRadiusFor(sample, anchor);
    if (slow && near) return stationarySince ?? sample.time;
    return null;
  }

  /// [sample] [anchor]'a bu kadar yakınsa "aynı yerde" sayılır. Aynı noktanın
  /// iki ölçümü en çok doğruluklarının toplamı kadar ayrışabilir; yarıçap en
  /// az [stationaryRadiusM], en çok [maxJitterRadiusM].
  double stationaryRadiusFor(LocationSample sample, LocationSample anchor) {
    final uncertainty = sample.accuracyM + anchor.accuracyM;
    return math.max(stationaryRadiusM, math.min(uncertainty, maxJitterRadiusM));
  }

  /// Cihazdan konum isterken kullanılacak mesafe filtresi (metre).
  int distanceFilterFor({required bool stationary}) => stationary ? 30 : 10;
}

class LocationSample {
  const LocationSample({
    required this.point,
    required this.time,
    this.speedMps = 0,
    this.accuracyM = 0,
    this.heading = 0,
    this.mocked = false,
  });

  final GeoPoint point;
  final DateTime time;
  final double speedMps;
  final double accuracyM;
  final double heading;

  /// Konum bir sahte konum uygulamasından geliyor (Android'de "sahte konum",
  /// iOS 15+'ta yazılımla taklit; D133).
  final bool mocked;
}
