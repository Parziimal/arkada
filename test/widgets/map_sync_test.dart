import 'dart:async';

import 'package:arkada_takip/core/geo/geo.dart';
import 'package:arkada_takip/core/location/location_source.dart';
import 'package:arkada_takip/core/location/upload_policy.dart';
import 'package:arkada_takip/data/models/user_location.dart';
import 'package:arkada_takip/data/repositories/location_repository.dart';
import 'package:arkada_takip/features/map/home_map_screen.dart';
import 'package:arkada_takip/state/app_lifecycle.dart';
import 'package:arkada_takip/state/location_tracker.dart';
import 'package:arkada_takip/state/providers.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/gestures.dart';
import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:maplibre_gl/maplibre_gl.dart' hide LocationSource, UserLocation;

import '../state/location_tracker_test.dart' show setLifecycle;
import 'helpers.dart';

const _viewId = 7;
const _channel = 'plugins.flutter.io/maplibre_gl_$_viewId';

/// Yerel harita yerine: görünüm "oluşur", kanal çağrıları kaydedilir.
class _RecordingMap extends MapLibreMethodChannel {
  bool _created = false;

  @override
  Widget buildView(
    Map<String, dynamic> creationParams,
    OnPlatformViewCreatedCallback onPlatformViewCreated,
    Set<Factory<OneSequenceGestureRecognizer>>? gestureRecognizers,
  ) {
    if (!_created) {
      _created = true;
      scheduleMicrotask(() => onPlatformViewCreated(_viewId));
    }
    return const SizedBox.expand();
  }
}

class _NoLocation implements LocationSource {
  @override
  Future<LocationAccess> checkAccess() async => LocationAccess.whileInUse;
  @override
  Future<LocationAccess> requestAccess({bool background = false}) async =>
      LocationAccess.whileInUse;
  @override
  Future<void> openSettings() async {}
  @override
  Future<void> openLocationSettings() async {}
  @override
  Future<LocationSample?> current() async => null;
  @override
  Stream<LocationSample> samples({
    required bool background,
    required int distanceFilterM,
    required String notificationTitle,
    required String notificationText,
  }) =>
      const Stream.empty();
}

/// D60: uygulama arka plandayken haritaya (yerel görünüme) hiçbir şey
/// gönderilmez; ön plana dönünce tek eşitlemeyle güncel hale gelir.
void main() {
  setUp(rootBundle.clear);

  testWidgets('arka planda harita eşitlenmez, dönünce en güncel konumla eşitlenir',
      (tester) async {
    final previousMap = MapLibrePlatform.createInstance;
    MapLibrePlatform.createInstance = _RecordingMap.new;
    addTearDown(() => MapLibrePlatform.createInstance = previousMap);

    final people = <String>[]; // her "people" kaynağı yazımının GeoJSON'u
    tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
      const MethodChannel(_channel),
      (call) async {
        final args = call.arguments;
        if (call.method == 'source#setGeoJson' && args is Map && args['sourceId'] == 'people') {
          people.add('${args['geojson']}');
        }
        return switch (call.method) {
          'map#queryRenderedFeatures' => <String, Object>{'features': <String>[]},
          'camera#move' || 'camera#animate' => true,
          _ => null,
        };
      },
    );
    addTearDown(() => tester.binding.defaultBinaryMessenger
        .setMockMethodCallHandler(const MethodChannel(_channel), null));

    final env = await TestEnv.create();
    await env.auth.signInWithEmail('demo@arkada.app', 'demo1234');
    await setLifecycle(AppLifecycleState.resumed);
    // Avatarlar gerçek zamanda çizilir (dart:ui), zamanlayıcılar sahte zamanda.
    Future<void> settle() async {
      for (var i = 0; i < 12; i++) {
        await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 20)));
        await tester.pump(const Duration(milliseconds: 200));
      }
    }

    late WidgetRef ref;
    await tester.pumpWidget(env.wrap(
      Consumer(builder: (context, r, _) {
        ref = r;
        return const HomeMapScreen();
      }),
      overrides: [locationSourceProvider.overrideWithValue(_NoLocation())],
    ));
    // Arka planda da süren tek şey benim konumum (paylaşım): haritadaki kendi
    // avatarımı her örnekte günceller.
    const home = GeoPoint(40.9900, 29.0300);
    Future<void> walkTo(GeoPoint p) async {
      unawaited(ref
          .read(locationTrackerProvider.notifier)
          .injectSample(LocationSample(point: p, time: DateTime.now(), speedMps: 1.4)));
      await settle();
    }


    await walkTo(home);
    await tester.binding.defaultBinaryMessenger.handlePlatformMessage(
      _channel,
      const StandardMethodCodec().encodeMethodCall(const MethodCall('map#onStyleLoaded')),
      (_) {},
    );
    await settle();
    expect(people, isNotEmpty, reason: 'stil yüklenince kişiler haritaya gitmeli');

    // Not: sahte Firestore'da anlık görüntü akışına `.first` ile abone olup
    // bırakmak sonraki yazımı kilitliyor; başlangıç noktası sabit.
    const ayseStart = GeoPoint(40.9876, 29.0287);
    Future<GeoPoint> moveAyse(double east) async {
      final p = offsetMeters(ayseStart, east, 0);
      final done = LocationRepository(env.db)
          .publish(UserLocation(uid: 'u_ayse', point: p, updatedAt: DateTime.now()));
      await tester.pump();
      await done;
      await settle();
      return p;
    }

    // Ön planda: değişiklik haritaya gider.
    var before = people.length;
    final p1 = await moveAyse(120);
    expect(people.length, greaterThan(before));
    expect(people.last, contains(p1.lng.toString()));

    // Arka plan: tolerans süresi içinde hâlâ eşitlenir, sonra hiç.
    await setLifecycle(AppLifecycleState.paused);
    await tester.pump(AppForeground.backgroundGrace);
    await settle();
    before = people.length;
    // Cepte yürüyorum: konumum yükleniyor ama görünmeyen haritaya gönderilmiyor.
    final walked = [for (var i = 1; i <= 3; i++) offsetMeters(home, 0, 60.0 * i)];
    for (final p in walked) {
      await walkTo(p);
    }
    // Arkadaşın konumu da arka planda dinlenmiyor (D59).
    final p2 = await moveAyse(300);
    expect(people.length, before, reason: 'arka planda harita kanalına yazım olmamalı');

    // Ön plan: tek eşitlemeyle en güncel hal (kendi son konumum + arkadaşınki).
    await setLifecycle(AppLifecycleState.resumed);
    await settle();
    expect(people.length, before + 1, reason: 'dönünce tek eşitleme');
    expect(people.last, contains(walked.last.lat.toString()));
    expect(people.last, contains(p2.lng.toString()));

    await tester.pumpWidget(const SizedBox());
    await settle();
  });
}
