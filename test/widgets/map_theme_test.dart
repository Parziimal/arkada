import 'package:arkada/core/location/location_source.dart';
import 'package:arkada/core/location/upload_policy.dart';
import 'package:arkada/core/map_style/map_style.dart';
import 'package:arkada/features/map/home_map_screen.dart';
import 'package:arkada/features/settings/settings_screen.dart';
import 'package:arkada/state/map_theme_provider.dart';
import 'package:arkada/state/providers.dart';
import 'package:arkada/state/settings_controller.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'dart:ui' show Tristate;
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

// İstanbul (tohum merkezi), 21 Haziran: batış 17:40 UTC, doğuş 02:32 UTC.
final _noon = DateTime.utc(2026, 6, 21, 12);
final _night = DateTime.utc(2026, 6, 21, 22);

Future<ProviderContainer> _container(TestEnv env, DateTime now) async {
  final c = ProviderContainer(overrides: [
    backendProvider.overrideWithValue(env.backend),
    sharedPrefsProvider.overrideWithValue(env.prefs),
    clockProvider.overrideWithValue(() => now),
  ]);
  addTearDown(c.dispose);
  return c;
}

void main() {
  test('otomatik gece kapalı: seçili tema; stil o temanın renklerinde', () async {
    final env = await TestEnv.create();
    final c = await _container(env, _night);
    expect(c.read(effectiveMapThemeProvider), MapThemeId.pastel);
    c.read(settingsProvider.notifier).setMapTheme(MapThemeId.paper);
    expect(c.read(effectiveMapThemeProvider), MapThemeId.paper);
    expect(c.read(mapStyleProvider), contains(MapPalette.paper.background));
    expect(env.prefs.getString('mapTheme'), 'paper');
  });

  test('otomatik gece açık: gece Gece, gündüz seçili tema', () async {
    final env = await TestEnv.create();
    await env.prefs.setString('mapTheme', 'paper');
    await env.prefs.setBool('autoNightMap', true);
    final night = await _container(env, _night);
    expect(night.read(effectiveMapThemeProvider), MapThemeId.night);
    expect(night.read(mapStyleProvider), contains(MapPalette.night.background));
    final day = await _container(env, _noon);
    expect(day.read(effectiveMapThemeProvider), MapThemeId.paper);
  });

  test('kayıtlı değer yoksa ya da bozuksa Pastel, otomatik gece kapalı', () async {
    final env = await TestEnv.create();
    await env.prefs.setString('mapTheme', 'neon');
    final c = await _container(env, _noon);
    expect(c.read(settingsProvider).mapTheme, MapThemeId.pastel);
    expect(c.read(settingsProvider).autoNightMap, isFalse);
  });

  testWidgets('Ayarlar → Görünüm: tema kartı ve otomatik gece anahtarı', (tester) async {
    tester.view.physicalSize = const Size(1080, 2400);
    tester.view.devicePixelRatio = 2.625;
    addTearDown(tester.view.reset);
    final env = await TestEnv.create();
    await env.auth.signInWithEmail('demo@arkada.app', 'demo1234');
    await tester.pumpWidget(env.wrap(const SettingsScreen()));
    await tester.pumpAndSettle();

    final night = find.byKey(const Key('map-theme-night'));
    final page = find.byWidgetPredicate(
      (w) => w is Scrollable && w.axisDirection == AxisDirection.down,
    );
    await tester.scrollUntilVisible(night.hitTestable(), 300, scrollable: page.first);
    await tester.tap(night);
    await tester.pumpAndSettle();
    expect(env.prefs.getString('mapTheme'), 'night');
    expect(find.bySemanticsLabel('Night'), findsOneWidget);
    expect(
      tester.getSemantics(night).flagsCollection.isSelected,
      Tristate.isTrue,
    );

    final auto = find.byKey(const Key('auto-night-map'));
    await tester.scrollUntilVisible(auto.hitTestable(), 200, scrollable: page.first);
    await tester.tap(auto);
    await tester.pumpAndSettle();
    expect(env.prefs.getBool('autoNightMap'), isTrue);
  });

  test('Yüksek kontrast otomatik gecede de değişmez (D113)', () async {
    final env = await TestEnv.create();
    await env.prefs.setString('mapTheme', 'contrast');
    await env.prefs.setBool('autoNightMap', true);
    final night = await _container(env, _night);
    expect(night.read(effectiveMapThemeProvider), MapThemeId.contrast);
    expect(night.read(mapStyleProvider), contains(MapPalette.contrast.roadPrimary));
  });

  for (final high in [true, false]) {
    testWidgets('telefonda kontrast artırılmışsa ${high ? '' : 'değilse '}Yüksek kontrast '
        '${high ? 'önerilir' : 'önerilmez'} (D113)', (tester) async {
      tester.view.physicalSize = const Size(1080, 2400);
      tester.view.devicePixelRatio = 2.625;
      addTearDown(tester.view.reset);
      if (high) {
        tester.platformDispatcher.accessibilityFeaturesTestValue =
            const FakeAccessibilityFeatures(highContrast: true);
        addTearDown(tester.platformDispatcher.clearAccessibilityFeaturesTestValue);
      }
      final env = await TestEnv.create();
      await env.auth.signInWithEmail('demo@arkada.app', 'demo1234');
      await tester.pumpWidget(env.wrap(const SettingsScreen()));
      await tester.pumpAndSettle();
      final page = find.byWidgetPredicate(
        (w) => w is Scrollable && w.axisDirection == AxisDirection.down,
      );
      final auto = find.byKey(const Key('auto-night-map'));
      await tester.scrollUntilVisible(auto.hitTestable(), 300, scrollable: page.first);
      final suggest = find.byKey(const Key('suggest-contrast-map'));
      if (!high) {
        expect(suggest, findsNothing);
        return;
      }
      expect(suggest, findsOneWidget);
      await tester.tap(find.descendant(of: suggest, matching: find.text('Use')));
      await tester.pumpAndSettle();
      expect(env.prefs.getString('mapTheme'), 'contrast');
      expect(suggest, findsNothing, reason: 'seçilince öneri kalkar');
    });
  }

  for (final theme in ['contrast', 'pastel']) {
    testWidgets('yürüyüş modunda 3B bina: ${theme == 'contrast' ? 'Yüksek kontrastta yok' : 'Pastel\'de var'} (D113)',
        (tester) async {
      tester.view.physicalSize = const Size(1080, 2400);
      tester.view.devicePixelRatio = 2.625;
      addTearDown(tester.view.reset);
      final map = FakeMapPlatform(create: true);
      final previous = MapLibrePlatform.createInstance;
      MapLibrePlatform.createInstance = () => map;
      addTearDown(() => MapLibrePlatform.createInstance = previous);
      final env = await TestEnv.create();
      await env.prefs.setBool('onboardingDone', true);
      await env.prefs.setString('mapTheme', theme);
      await env.prefs.setString('mapMode', 'walking');
      await env.auth.signInWithEmail('demo@arkada.app', 'demo1234');
      await tester.pumpWidget(env.wrap(const HomeMapScreen(), overrides: [
        locationSourceProvider.overrideWithValue(_Quiet()),
      ]));
      Future<void> settle() async {
        for (var i = 0; i < 10; i++) {
          await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 20)));
          await tester.pump(const Duration(milliseconds: 100));
        }
      }

      await settle();
      map.onMapStyleLoadedPlatform(null);
      await settle();
      final flat = theme == 'contrast';
      expect(map.visibility[MapStyleBuilder.building3dLayer], !flat);
      expect(map.visibility[MapStyleBuilder.buildingGhslLayer], !flat);
      expect(map.visibility[MapStyleBuilder.building2dLayer], flat);
    });
  }
}
