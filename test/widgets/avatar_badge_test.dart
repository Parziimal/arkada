// D101: haritada avatar rozetleri — araçtaki arkadaşa 🚗, hayalet modda
// kendi avatarımda 👻. Durum rozeti (D53) her zaman öncelikli.
import 'dart:ui' as ui;

import 'package:arkada/core/geo/geo.dart';
import 'package:arkada/core/map_style/map_theme.dart';
import 'package:arkada/data/models/app_user.dart';
import 'package:arkada/core/location/location_source.dart';
import 'package:arkada/core/location/motion.dart';
import 'package:arkada/core/location/upload_policy.dart';
import 'package:arkada/data/models/user_location.dart';
import 'package:arkada/features/map/home_map_screen.dart';
import 'package:arkada/state/providers.dart';
import 'package:arkada/state/settings_controller.dart';
import 'package:arkada/theme/accent.dart';
import 'package:arkada/widgets/avatar_renderer.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:maplibre_gl/maplibre_gl.dart' show MapLibrePlatform;

import 'helpers.dart';
import 'fake_map_platform.dart';

/// İzin var; konumum sabit bir noktada (hayalet modu kapatınca paylaşım
/// yeniden başlar, izin akışı sorar).
class _Here implements LocationSource {
  _Here(this.point);

  final GeoPoint point;

  LocationSample get _sample => LocationSample(point: point, time: DateTime.now());

  @override
  Future<LocationAccess> checkAccess() async => LocationAccess.always;
  @override
  Future<LocationAccess> requestAccess({bool background = false}) async => LocationAccess.always;
  @override
  Future<void> openSettings() async {}
  @override
  Future<void> openLocationSettings() async {}
  @override
  Future<LocationSample?> current() async => _sample;
  @override
  Stream<LocationSample> samples({
    required bool background,
    required int distanceFilterM,
    required String notificationTitle,
    required String notificationText,
  }) =>
      Stream.value(_sample);
}

UserLocation _loc(double speed, {Duration age = Duration.zero}) => UserLocation(
      uid: 'u',
      point: const GeoPoint(41, 29),
      updatedAt: DateTime(2026, 12, 12, 12).subtract(age),
      accuracyM: 8,
      heading: 0,
      speedMps: speed,
    );

void main() {
  setUp(rootBundle.clear);

  test('rozet yalnız araçtayken ve konum tazeyken', () {
    final now = DateTime(2026, 12, 12, 12);
    expect(motionBadge(_loc(12), now), '🚗');
    expect(motionBadge(_loc(UploadPolicy.drivingSpeedMps), now), '🚗');
    expect(motionBadge(_loc(2.5), now), isNull, reason: 'yürüyene rozet yok');
    expect(motionBadge(_loc(0), now), isNull);
    expect(motionBadge(_loc(12, age: const Duration(minutes: 3)), now), isNull,
        reason: 'eski konumda araçta denmez');
  });

  testWidgets('haritada: araçtaki Can 🚗, durumlu Ayşe kendi rozeti, hayalet modda ben 👻',
      (tester) async {
    tester.view.physicalSize = const Size(1080, 2400);
    tester.view.devicePixelRatio = 2.625;
    addTearDown(tester.view.reset);
    // Görünüm "oluşur", stil yüklenince katmanlar kurulur.
    final map = FakeMapPlatform(create: true);
    final previousMap = MapLibrePlatform.createInstance;
    MapLibrePlatform.createInstance = () => map;
    addTearDown(() => MapLibrePlatform.createInstance = previousMap);
    final env = await TestEnv.create();
    await env.prefs.setBool('onboardingDone', true);
    await env.auth.signInWithEmail('demo@arkada.app', 'demo1234');
    final here = env.backend.seed!.center;
    late WidgetRef ref;
    await tester.pumpWidget(env.wrap(
      Consumer(builder: (context, r, _) {
        ref = r;
        return const HomeMapScreen();
      }),
      overrides: [locationSourceProvider.overrideWithValue(_Here(here))],
    ));
    Future<void> settle() async {
      for (var i = 0; i < 20; i++) {
        await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 20)));
        await tester.pump(const Duration(milliseconds: 100));
      }
    }

    await settle();
    map.onMapStyleLoadedPlatform(null);
    await settle();
    final state = tester.state<HomeMapScreenState>(find.byType(HomeMapScreen));
    Map<String, String> sigs() => state.debugLayers!.debugImageSignatures;
    String? badgeOf(String imageId) {
      final b = sigs()[imageId]!.split('|')[6];
      return b == 'null' ? null : b;
    }

    printOnFailure('avatarlar: ${sigs()}');
    // Demo dünyasında Can ~12,6 m/sn ile tur atıyor, durumu yok.
    expect(badgeOf('avatar-u_can-f'), '🚗');
    // Ayşe yürüyor (~2,6 m/sn) ama durumu var: durum rozeti kalır.
    expect(badgeOf('avatar-u_ayse-f'), '☕');
    // Zeynep duruyor, durumu var.
    expect(badgeOf('avatar-u_zeynep-f'), '📖');
    expect(badgeOf('avatar-u_demo-f-me'), isNull);

    ref.read(settingsProvider.notifier).setGhostMode(true);
    await settle();
    expect(badgeOf('avatar-u_demo-f-me'), '👻');

    ref.read(settingsProvider.notifier).setGhostMode(false);
    await settle();
    expect(badgeOf('avatar-u_demo-f-me'), isNull);

    // Vurgu rengi değişince kendi avatarım yeni halkayla yeniden çizilir (D106).
    String ringOf(String imageId) => sigs()[imageId]!.split('|').last;
    expect(ringOf('avatar-u_demo-f-me'), '${AccentColor.pink.color.toARGB32()}');
    ref.read(settingsProvider.notifier).setAccent(AccentColor.mint);
    await settle();
    expect(ringOf('avatar-u_demo-f-me'), '${AccentColor.mint.color.toARGB32()}');
    expect(sigs()['avatar-u_can-f']!.split('|'), hasLength(7),
        reason: 'arkadaşın halkası beyaz, imzasında renk yok');
  });

  testWidgets('Neon temada arkadaş halkaları camgöbeği, benimki vurgu renginde (D138)',
      (tester) async {
    tester.view.physicalSize = const Size(1080, 2400);
    tester.view.devicePixelRatio = 2.625;
    addTearDown(tester.view.reset);
    final map = FakeMapPlatform(create: true);
    final previousMap = MapLibrePlatform.createInstance;
    MapLibrePlatform.createInstance = () => map;
    addTearDown(() => MapLibrePlatform.createInstance = previousMap);
    final env = await TestEnv.create();
    await env.prefs.setBool('onboardingDone', true);
    await env.prefs.setString('mapTheme', MapThemeId.neon.name);
    await env.auth.signInWithEmail('demo@arkada.app', 'demo1234');
    final here = env.backend.seed!.center;
    await tester.pumpWidget(env.wrap(
      const HomeMapScreen(),
      overrides: [locationSourceProvider.overrideWithValue(_Here(here))],
    ));
    Future<void> settle() async {
      for (var i = 0; i < 20; i++) {
        await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 20)));
        await tester.pump(const Duration(milliseconds: 100));
      }
    }

    await settle();
    map.onMapStyleLoadedPlatform(null);
    await settle();
    final sigs = tester.state<HomeMapScreenState>(find.byType(HomeMapScreen))
        .debugLayers!
        .debugImageSignatures;
    printOnFailure('avatarlar: $sigs');
    expect(sigs['avatar-u_can-f']!.split('|').last, '${0xFF00E5FF}');
    expect(sigs['avatar-u_demo-f-me']!.split('|').last, '${AccentColor.pink.color.toARGB32()}');
  });

  testWidgets('halka rengi çizilen avatarda: beyaz, temanın rengi, benim vurgum', (tester) async {
    const user = AppUser(uid: 'u1', displayName: 'Ayşe');
    Future<Color> ringPixel({Color? baseRing, bool me = false}) async {
      return (await tester.runAsync(() async {
        final png = await AvatarRenderer.renderInDart(
          user,
          highlight: me,
          highlightColor: const Color(0xFFFF8FAB),
          baseRing: baseRing,
        );
        final codec = await ui.instantiateImageCodec(png);
        final image = (await codec.getNextFrame()).image;
        final data = (await image.toByteData(format: ui.ImageByteFormat.rawRgba))!;
        // Halka: merkezin (s/2, s/2-4) tam üstünde, yarıçap + 3.
        const s = AvatarRenderer.size;
        const x = s ~/ 2;
        const y = (s / 2 - 4 - (s / 2 - 14) - 3) ~/ 1;
        final i = (y * image.width + x) * 4;
        return Color.fromARGB(
          data.getUint8(i + 3),
          data.getUint8(i),
          data.getUint8(i + 1),
          data.getUint8(i + 2),
        );
      }))!;
    }

    expect(await ringPixel(), const Color(0xFFFFFFFF));
    expect(await ringPixel(baseRing: const Color(0xFF00E5FF)), const Color(0xFF00E5FF));
    expect(
      await ringPixel(baseRing: const Color(0xFF00E5FF), me: true),
      const Color(0xFFFF8FAB),
      reason: 'benim halkam temadan bağımsız',
    );
  });
}

