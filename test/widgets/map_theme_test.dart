import 'package:arkada/core/map_style/map_theme.dart';
import 'package:arkada/features/settings/settings_screen.dart';
import 'package:arkada/state/map_theme_provider.dart';
import 'package:arkada/state/providers.dart';
import 'package:arkada/state/settings_controller.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'dart:ui' show Tristate;
import 'package:flutter_test/flutter_test.dart';

import 'helpers.dart';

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
}
