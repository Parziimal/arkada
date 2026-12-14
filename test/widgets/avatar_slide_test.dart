// D107: konumu değişen avatar haritada eski yerinden yenisine 600 ms'de kayar;
// "animasyonları kaldır" açıksa ve uzak sıçramada doğrudan yeni yerde çizilir.
import 'dart:convert';

import 'package:arkada/core/geo/geo.dart';
import 'package:arkada/core/location/location_source.dart';
import 'package:arkada/core/location/upload_policy.dart';
import 'package:arkada/data/models/app_user.dart';
import 'package:arkada/features/map/home_map_screen.dart';
import 'package:arkada/features/map/map_layers.dart';
import 'package:arkada/state/providers.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:maplibre_gl/maplibre_gl.dart' show MapLibrePlatform;

import 'fake_map_platform.dart';
import 'helpers.dart';

class _Quiet implements LocationSource {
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

/// Konum izni var, konumum sabit.
class _Here extends _Quiet {
  @override
  Future<LocationAccess> checkAccess() async => LocationAccess.always;
  @override
  Future<LocationSample?> current() async =>
      LocationSample(point: const GeoPoint(40.99, 29.03), time: DateTime.now());
  @override
  Stream<LocationSample> samples({
    required bool background,
    required int distanceFilterM,
    required String notificationTitle,
    required String notificationText,
  }) =>
      Stream.value(LocationSample(point: const GeoPoint(40.99, 29.03), time: DateTime.now()));
}

const _uid = 'u_slide';
const _user = AppUser(uid: _uid, displayName: 'Kayan Kişi');
const _a = GeoPoint(41.0000, 29.0000);
const _b = GeoPoint(41.0009, 29.0000); // ~100 m kuzey
const _far = GeoPoint(41.1000, 29.0000); // ~11 km

/// Test kişisinin peopleSource'a yazılan konumları (enlem), sırayla.
List<double> _writtenLats(FakeMapPlatform map) => [
      for (final w in map.geoJsonWrites[MapLayers.peopleSource] ?? const <String>[])
        for (final f in (jsonDecode(w)['features'] as List))
          if (f['id'] == _uid) ((f['geometry']['coordinates'] as List)[1] as num).toDouble(),
    ];

Future<(FakeMapPlatform, HomeMapScreenState)> _pumpMap(
  WidgetTester tester, {
  LocationSource? location,
}) async {
  tester.view.physicalSize = const Size(1080, 2400);
  tester.view.devicePixelRatio = 2.625;
  addTearDown(tester.view.reset);
  final map = FakeMapPlatform(create: true);
  final previous = MapLibrePlatform.createInstance;
  MapLibrePlatform.createInstance = () => map;
  addTearDown(() => MapLibrePlatform.createInstance = previous);
  final env = await TestEnv.create();
  await env.prefs.setBool('onboardingDone', true);
  await env.auth.signInWithEmail('demo@arkada.app', 'demo1234');
  await tester.pumpWidget(env.wrap(const HomeMapScreen(), overrides: [
    locationSourceProvider.overrideWithValue(location ?? _Quiet()),
  ]));
  for (var i = 0; i < 10; i++) {
    await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 20)));
    await tester.pump(const Duration(milliseconds: 100));
  }
  map.onMapStyleLoadedPlatform(null);
  for (var i = 0; i < 10; i++) {
    await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 20)));
    await tester.pump(const Duration(milliseconds: 100));
  }
  return (map, tester.state<HomeMapScreenState>(find.byType(HomeMapScreen)));
}

/// Ana haritanın kendi katmanlarıyla aynı yerel haritada ayrı bir katman
/// yöneticisi: yalnız test kişisini çizer, ekranın eşitlemesi karışmaz.
Future<MapLayers> _layers(WidgetTester tester, HomeMapScreenState state, {required bool animate}) async {
  final layers = MapLayers(state.debugLayers!.controller)..animateMoves = animate;
  await tester.runAsync(layers.init);
  addTearDown(layers.dispose);
  return layers;
}

Future<void> _set(WidgetTester tester, MapLayers layers, GeoPoint p) async {
  await tester.runAsync(() => layers.setPeople([PersonMarker(user: _user, point: p)]));
}

void main() {
  setUp(rootBundle.clear);

  testWidgets('yeni konuma 600 ms\'de kayar, son kare tam hedefte', (tester) async {
    final (map, state) = await _pumpMap(tester);
    expect(state.debugLayers!.animateMoves, isTrue, reason: 'varsayılan: animasyon açık');
    final layers = await _layers(tester, state, animate: true);

    await _set(tester, layers, _a);
    expect(_writtenLats(map), [_a.lat], reason: 'ilk görünüşte kayma yok');

    await _set(tester, layers, _b);
    expect(layers.debugAnimating, isTrue);
    await tester.pump(const Duration(milliseconds: 16)); // ilk kare: başlangıç
    await tester.pump(const Duration(milliseconds: 300));
    await tester.runAsync(() => Future<void>.delayed(Duration.zero));
    final mid = layers.debugShownPeople[_uid]!.lat;
    expect(mid, greaterThan(_a.lat));
    expect(mid, lessThan(_b.lat));

    for (var i = 0; i < 6; i++) {
      await tester.pump(const Duration(milliseconds: 100));
      await tester.runAsync(() => Future<void>.delayed(Duration.zero));
    }
    expect(layers.debugAnimating, isFalse);
    expect(layers.debugShownPeople[_uid], _b);
    final lats = _writtenLats(map);
    expect(lats.last, _b.lat, reason: 'son kare tam hedefte');
    final between = lats.where((l) => l > _a.lat && l < _b.lat).toList();
    expect(between, isNotEmpty, reason: 'ara konumlar gönderildi: $lats');
    expect(between.length, lessThanOrEqualTo(16), reason: '~25 kare/sn sınırı: $lats');
    for (var i = 1; i < lats.length; i++) {
      expect(lats[i], greaterThanOrEqualTo(lats[i - 1]), reason: 'geri sıçrama yok: $lats');
    }

    // Uzak sıçrama (ör. uygulamaya saatler sonra dönüş) kaydırılmaz.
    final before = _writtenLats(map).length;
    await _set(tester, layers, _far);
    expect(layers.debugAnimating, isFalse);
    expect(_writtenLats(map).sublist(before), [_far.lat]);
  });

  testWidgets('kayma yarıdayken yeni konum gelirse eski hedefe sıçramaz', (tester) async {
    final (map, state) = await _pumpMap(tester);
    final layers = await _layers(tester, state, animate: true);
    await _set(tester, layers, _a);
    await _set(tester, layers, _b);
    await tester.pump(const Duration(milliseconds: 16));
    await tester.pump(const Duration(milliseconds: 300));
    await tester.runAsync(() => Future<void>.delayed(Duration.zero));
    // Kişi geri döndü: yeni hedef başlangıç noktası.
    await _set(tester, layers, _a);
    for (var i = 0; i < 10; i++) {
      await tester.pump(const Duration(milliseconds: 100));
      await tester.runAsync(() => Future<void>.delayed(Duration.zero));
    }
    final lats = _writtenLats(map);
    expect(lats.last, _a.lat);
    expect(lats, isNot(contains(_b.lat)), reason: 'eski hedef hiç çizilmedi: $lats');
  });

  testWidgets('"animasyonları kaldır" açıksa avatar doğrudan yeni yerde', (tester) async {
    tester.platformDispatcher.accessibilityFeaturesTestValue =
        const FakeAccessibilityFeatures(disableAnimations: true);
    addTearDown(tester.platformDispatcher.clearAccessibilityFeaturesTestValue);
    final (map, state) = await _pumpMap(tester);
    expect(state.debugLayers!.animateMoves, isFalse);
    final layers = await _layers(tester, state, animate: state.debugLayers!.animateMoves);
    await _set(tester, layers, _a);
    await _set(tester, layers, _b);
    expect(layers.debugAnimating, isFalse);
    expect(_writtenLats(map), [_a.lat, _b.lat]);
  });

  for (final reduce in [false, true]) {
    testWidgets('konumuma dön: kamera ${reduce ? 'doğrudan geçer ("animasyonları kaldır")' : 'kayarak gider'} (D108)',
        (tester) async {
      if (reduce) {
        tester.platformDispatcher.accessibilityFeaturesTestValue =
            const FakeAccessibilityFeatures(disableAnimations: true);
        addTearDown(tester.platformDispatcher.clearAccessibilityFeaturesTestValue);
      }
      final (map, _) = await _pumpMap(tester, location: _Here());
      expect(map.cameraCalls, isNotEmpty, reason: 'açılışta kamera konumlandı');
      if (reduce) {
        expect(map.cameraCalls.toSet(), {'move'}, reason: 'açılışta da hiç kayma yok');
      }
      map.cameraCalls.clear();
      await tester.tap(find.byTooltip('My location'));
      for (var i = 0; i < 5; i++) {
        await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 20)));
        await tester.pump(const Duration(milliseconds: 100));
      }
      expect(map.cameraCalls, [reduce ? 'move' : 'animate']);
    });
  }
}
