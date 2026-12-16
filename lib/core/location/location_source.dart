import 'dart:async';
import 'dart:io' show Platform;
import 'dart:ui' show Color;

import 'package:flutter/foundation.dart';
import 'package:geolocator/geolocator.dart';

import '../geo/geo.dart';
import 'upload_policy.dart';

enum LocationAccess {
  /// Konum servisi (GPS) kapalı.
  serviceDisabled,
  denied,
  deniedForever,
  whileInUse,
  always,
}

/// Cihaz konumu soyutlaması (testlerde sahtesi kullanılır).
abstract class LocationSource {
  Future<LocationAccess> checkAccess();

  /// Sistemin izin diyaloğunu gösterir. Önce "uygulama kullanılırken"; zaten
  /// verilmişse ve [background] true ise "her zaman" istenir (Android 11+ bunu
  /// ayarlar sayfasına yönlendirerek yapar).
  Future<LocationAccess> requestAccess({bool background = false});

  Future<void> openSettings();

  /// Telefonun konum servisi kapalıysa (uygulama izni değil) açılacak sistem
  /// sayfası (D64).
  Future<void> openLocationSettings();

  Future<LocationSample?> current();

  /// [background]: Android'de ön plan servisi bildirimiyle arka planda da
  /// konum alınır; iOS'ta arka plan konum güncellemeleri açılır.
  Stream<LocationSample> samples({
    required bool background,
    required int distanceFilterM,
    required String notificationTitle,
    required String notificationText,
  });
}

class GeolocatorLocationSource implements LocationSource {
  const GeolocatorLocationSource();

  static LocationAccess _map(LocationPermission p) => switch (p) {
        LocationPermission.always => LocationAccess.always,
        LocationPermission.whileInUse => LocationAccess.whileInUse,
        LocationPermission.deniedForever => LocationAccess.deniedForever,
        _ => LocationAccess.denied,
      };

  @override
  Future<LocationAccess> checkAccess() async {
    if (!await Geolocator.isLocationServiceEnabled()) {
      return LocationAccess.serviceDisabled;
    }
    return _map(await Geolocator.checkPermission());
  }

  @override
  Future<LocationAccess> requestAccess({bool background = false}) async {
    final current = await Geolocator.checkPermission();
    if (current == LocationPermission.deniedForever) {
      return LocationAccess.deniedForever;
    }
    if (current == LocationPermission.whileInUse && background) {
      // İkinci istek "her zaman" iznini ister. Android 10: diyalogda "Her zaman
      // izin ver" seçeneği çıkar; Android 11+: sistem doğrudan bu uygulamanın
      // konum izni sayfasını açar (ayrıca ayarlar açmaya gerek yok, açarsak
      // kullanıcı üst üste iki ayar ekranı görür); iOS: "Her zaman" diyaloğu.
      await Geolocator.requestPermission();
      return _map(await Geolocator.checkPermission());
    }
    if (current == LocationPermission.denied) {
      return _map(await Geolocator.requestPermission());
    }
    return _map(current);
  }

  @override
  Future<void> openSettings() async {
    await Geolocator.openAppSettings();
  }

  @override
  Future<void> openLocationSettings() async {
    await Geolocator.openLocationSettings();
  }

  static LocationSample _sample(Position p) => LocationSample(
        point: GeoPoint(p.latitude, p.longitude),
        time: p.timestamp,
        speedMps: p.speed < 0 ? 0 : p.speed,
        accuracyM: p.accuracy,
        heading: p.heading < 0 ? 0 : p.heading,
        mocked: p.isMocked,
      );

  @override
  Future<LocationSample?> current() async {
    try {
      final last = await Geolocator.getLastKnownPosition();
      if (last != null) return _sample(last);
      final p = await Geolocator.getCurrentPosition(
        locationSettings: const LocationSettings(
          accuracy: LocationAccuracy.high,
          timeLimit: Duration(seconds: 15),
        ),
      );
      return _sample(p);
    } catch (_) {
      return null;
    }
  }

  @override
  Stream<LocationSample> samples({
    required bool background,
    required int distanceFilterM,
    required String notificationTitle,
    required String notificationText,
  }) {
    final LocationSettings settings;
    if (!kIsWeb && Platform.isAndroid) {
      settings = AndroidSettings(
        accuracy: LocationAccuracy.high,
        distanceFilter: distanceFilterM,
        // Mesafe filtresi 0: canlı navigasyon (D147), her saniye konum.
        intervalDuration: Duration(seconds: distanceFilterM == 0 ? 1 : 5),
        foregroundNotificationConfig: background
            ? ForegroundNotificationConfig(
                notificationTitle: notificationTitle,
                notificationText: notificationText,
                enableWakeLock: false,
                setOngoing: true,
                // Durum çubuğunda beyaz iğne (varsayılan uygulama simgesi
                // orada beyaz bir kare olarak görünür). Kaynak küçültmeye
                // karşı res/raw/arkada_keep.xml korur (D74).
                notificationIcon: const AndroidResource(
                  name: 'ic_stat_arkada',
                  defType: 'drawable',
                ),
                color: const Color(0xFFFF8FAB),
              )
            : null,
      );
    } else if (!kIsWeb && Platform.isIOS) {
      settings = AppleSettings(
        accuracy: LocationAccuracy.high,
        distanceFilter: distanceFilterM,
        activityType: ActivityType.other,
        // iOS hareketsizlikte güncellemeleri kendiliğinden durdurursa, arka
        // plandaki uygulama onları yeniden başlatamaz; kullanıcı uygulamayı
        // açana kadar paylaşım donar. Arka planda paylaşırken durdurma yok
        // (DECISIONS D35).
        pauseLocationUpdatesAutomatically: !background,
        allowBackgroundLocationUpdates: background,
        showBackgroundLocationIndicator: background,
      );
    } else {
      settings = LocationSettings(distanceFilter: distanceFilterM);
    }
    return Geolocator.getPositionStream(locationSettings: settings).map(_sample);
  }
}
