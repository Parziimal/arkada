import 'dart:math' as math;

import 'package:arkada_takip/app.dart';
import 'package:arkada_takip/core/location/location_source.dart';
import 'package:arkada_takip/core/location/upload_policy.dart';
import 'package:arkada_takip/features/auth/login_screen.dart';
import 'package:arkada_takip/features/auth/sign_in_flow.dart' show linkSourceProvider;
import 'package:arkada_takip/features/map/home_map_screen.dart';
import 'package:arkada_takip/features/places/place_search_screen.dart';
import 'package:arkada_takip/features/settings/settings_screen.dart';
import 'package:arkada_takip/state/providers.dart';
import 'package:arkada_takip/state/settings_controller.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart' show rootBundle;
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:maplibre_gl/maplibre_gl.dart' hide LocationSource;

import 'helpers.dart';

/// D77: koyu tema (GELISTIRME_PLANI §4.2–4.3).
void main() {
  setUp(rootBundle.clear);

  group('renkler', () {
    final dark = buildTheme(Brightness.dark);
    final light = buildTheme();

    test('koyu tema plandaki tabloyla aynı', () {
      expect(dark.brightness, Brightness.dark);
      expect(dark.scaffoldBackgroundColor, const Color(0xFF17141F));
      expect(dark.cardTheme.color, const Color(0xFF221D2E));
      expect(dark.bottomSheetTheme.backgroundColor, const Color(0xFF221D2E));
      expect(dark.colorScheme.onSurface, const Color(0xFFEDE7F6));
      expect(dark.colorScheme.onSurfaceVariant, const Color(0xFFB9AFC8));
      expect(dark.colorScheme.primary, const Color(0xFFFF8FAB));
      expect(dark.inputDecorationTheme.fillColor, const Color(0xFF2A2438));
      expect(dark.extension<ArkadaColors>(), ArkadaColors.dark);
      // Açık tema değişmedi.
      expect(light.brightness, Brightness.light);
      expect(light.scaffoldBackgroundColor, AppColors.cream);
      expect(light.cardTheme.color, Colors.white);
      expect(light.extension<ArkadaColors>(), ArkadaColors.light);
    });

    test('koyu temada yazı ve zemin kontrastı en az 4,5:1 (WCAG AA)', () {
      final text = dark.colorScheme.onSurface;
      final muted = dark.colorScheme.onSurfaceVariant;
      for (final (name, bg) in [
        ('zemin', dark.scaffoldBackgroundColor),
        ('kart', dark.cardTheme.color!),
        ('girdi', dark.inputDecorationTheme.fillColor!),
        ('pembe vurgu', ArkadaColors.dark.roseTint),
        ('lavanta vurgu', ArkadaColors.dark.lavenderTint),
      ]) {
        expect(_contrast(text, bg), greaterThanOrEqualTo(4.5), reason: 'yazı / $name');
        expect(_contrast(muted, bg), greaterThanOrEqualTo(4.5), reason: 'ikincil yazı / $name');
      }
      for (final t in [dark, light]) {
        expect(_contrast(t.colorScheme.onPrimary, t.colorScheme.primary), greaterThanOrEqualTo(4.5),
            reason: '${t.brightness}: dolu düğme yazısı');
      }
    });

    test('pastel etiketler iki temada da koyu yazıyla okunur', () {
      for (final chip in const [
        Color(0xFFB9FBC0), // katılıyor
        Color(0xFFE0E0E0), // gelmiyor
        Color(0xFFFFE5A0), // davetli
        Color(0xFFFFE0B2), // "Yeni" izleyici
      ]) {
        expect(_contrast(AppColors.ink, chip), greaterThanOrEqualTo(4.5), reason: '$chip');
      }
    });

    test('tema ayarı: varsayılan sistem, bilinmeyen değer sistem', () {
      expect(parseThemeMode(null), ThemeMode.system);
      expect(parseThemeMode('dark'), ThemeMode.dark);
      expect(parseThemeMode('light'), ThemeMode.light);
      expect(parseThemeMode('mor'), ThemeMode.system);
      final mid = ArkadaColors.light.lerp(ArkadaColors.dark, 0.5);
      expect(mid.roseTint, Color.lerp(ArkadaColors.light.roseTint, ArkadaColors.dark.roseTint, 0.5));
    });
  });

  testWidgets('Ayarlar → Görünüm: seçim uygulamayı değiştirir ve kalıcı', (tester) async {
    tester.view.physicalSize = const Size(1080, 2400);
    tester.view.devicePixelRatio = 2.625;
    addTearDown(tester.view.reset);
    final env = await TestEnv.create();
    expect(env.prefs.getString('themeMode'), isNull);

    // Gerçek uygulama kabuğu: oturum kapalı → giriş ekranı.
    await tester.pumpWidget(ProviderScope(
      overrides: [
        backendProvider.overrideWithValue(env.backend),
        sharedPrefsProvider.overrideWithValue(env.prefs),
        linkSourceProvider.overrideWithValue(env.links),
      ],
      child: const ArkadaApp(),
    ));
    await tester.pumpAndSettle();
    Brightness brightness() => Theme.of(tester.element(find.byType(LoginScreen))).brightness;
    final container = ProviderScope.containerOf(tester.element(find.byType(LoginScreen)));
    // Test cihazı açık modda: "Sistem" açık tema verir.
    expect(container.read(settingsProvider).themeMode, ThemeMode.system);
    expect(brightness(), Brightness.light);

    container.read(settingsProvider.notifier).setThemeMode(ThemeMode.dark);
    await tester.pumpAndSettle();
    expect(brightness(), Brightness.dark);
    expect(env.prefs.getString('themeMode'), 'dark');

    // Sistem koyuya geçince "Sistem" seçeneği izler.
    container.read(settingsProvider.notifier).setThemeMode(ThemeMode.system);
    tester.platformDispatcher.platformBrightnessTestValue = Brightness.dark;
    addTearDown(tester.platformDispatcher.clearPlatformBrightnessTestValue);
    await tester.pumpAndSettle();
    expect(brightness(), Brightness.dark);
    expect(env.prefs.getString('themeMode'), 'system');
  });

  testWidgets('Ayarlar ekranındaki düğme ayarı yazar', (tester) async {
    tester.view.physicalSize = const Size(1080, 2400);
    tester.view.devicePixelRatio = 2.625;
    addTearDown(tester.view.reset);
    final env = await TestEnv.create(locale: 'tr');
    await env.auth.signInWithEmail('demo@arkada.app', 'demo1234');
    await tester.pumpWidget(env.wrap(
      const SettingsScreen(),
      locale: 'tr',
      overrides: [locationSourceProvider.overrideWithValue(_QuietLocation())],
    ));
    await tester.pumpAndSettle();
    final koyu = find.descendant(of: find.byKey(const Key('theme-mode')), matching: find.text('Koyu'));
    // Liste tembel kurulur: önce kurulana dek kaydır, sonra ekrana getir.
    await tester.scrollUntilVisible(koyu, 200);
    await tester.ensureVisible(koyu);
    await tester.pumpAndSettle();
    await tester.tap(koyu);
    await tester.pumpAndSettle();
    expect(env.prefs.getString('themeMode'), 'dark');
  });

  testWidgets('koyu temada harita üstü açık kalır, haritadan açılan sayfa koyu', (tester) async {
    tester.view.physicalSize = const Size(1080, 2400);
    tester.view.devicePixelRatio = 2.625;
    addTearDown(tester.view.reset);
    final previousMap = MapLibrePlatform.createInstance;
    MapLibrePlatform.createInstance = _NoMap.new;
    addTearDown(() => MapLibrePlatform.createInstance = previousMap);
    final env = await TestEnv.create();
    await env.prefs.setBool('onboardingDone', true);
    await env.auth.signInWithEmail('demo@arkada.app', 'demo1234');
    await tester.pumpWidget(env.wrap(
      const HomeMapScreen(),
      theme: (_) => buildTheme(Brightness.dark),
      overrides: [locationSourceProvider.overrideWithValue(_QuietLocation())],
    ));
    for (var i = 0; i < 10; i++) {
      await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 20)));
      await tester.pump(const Duration(milliseconds: 100));
    }
    final search = find.byKey(const Key('map-search'));
    expect(Theme.of(tester.element(search)).brightness, Brightness.light,
        reason: 'harita açık renkli: üstündeki arama çubuğu da');
    await tester.tap(search);
    await tester.pumpAndSettle();
    expect(Theme.of(tester.element(find.byType(PlaceSearchScreen))).brightness, Brightness.dark,
        reason: 'haritadan açılan sayfa uygulamanın temasında');
  });
}

double _luminance(Color c) {
  double ch(double v) => v <= 0.03928 ? v / 12.92 : math.pow((v + 0.055) / 1.055, 2.4).toDouble();
  return 0.2126 * ch(c.r) + 0.7152 * ch(c.g) + 0.0722 * ch(c.b);
}

double _contrast(Color a, Color b) {
  final la = _luminance(a);
  final lb = _luminance(b);
  return (math.max(la, lb) + 0.05) / (math.min(la, lb) + 0.05);
}

class _QuietLocation implements LocationSource {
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

class _NoMap extends MapLibreMethodChannel {
  @override
  Widget buildView(
    Map<String, dynamic> creationParams,
    OnPlatformViewCreatedCallback onPlatformViewCreated,
    Set<Factory<OneSequenceGestureRecognizer>>? gestureRecognizers,
  ) =>
      const ColoredBox(color: Color(0xFFEDE7F6));

  @override
  // ignore: must_call_super
  void dispose() {}
}
