import 'package:arkada/core/map_style/map_theme.dart';
import 'package:arkada/features/map/snowfall.dart';
import 'package:arkada/features/settings/appearance_setting.dart';
import 'package:arkada/state/settings_controller.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import 'helpers.dart';

/// Kış temasında isteğe bağlı kar (D139).
void main() {
  Future<WidgetRef> pumpOverlay(
    WidgetTester tester,
    TestEnv env, {
    bool reduceMotion = false,
  }) async {
    late WidgetRef ref;
    await tester.pumpWidget(env.wrap(Consumer(builder: (context, r, _) {
      ref = r;
      return MediaQuery(
        data: MediaQuery.of(context).copyWith(disableAnimations: reduceMotion),
        child: const Stack(children: [Positioned.fill(child: SnowfallOverlay())]),
      );
    })));
    await tester.pump();
    return ref;
  }

  testWidgets('yalnız ayar açık ve harita Kış iken kar yağar', (tester) async {
    final env = await TestEnv.create();
    final ref = await pumpOverlay(tester, env);
    final snow = find.byKey(const Key('snowfall'));
    expect(snow, findsNothing, reason: 'varsayılan kapalı');

    ref.read(settingsProvider.notifier).setSnowfall(true);
    await tester.pump();
    expect(snow, findsNothing, reason: 'harita Pastel');

    ref.read(settingsProvider.notifier).setMapTheme(MapThemeId.winter);
    await tester.pump();
    expect(snow, findsOneWidget);
    // Dokunuşları geçirir.
    expect(find.ancestor(of: snow, matching: find.byType(IgnorePointer)), findsWidgets);
    // Kare kare ilerler (zamanlayıcıyla, 24 kare/sn).
    await tester.pump(const Duration(milliseconds: 100));

    ref.read(settingsProvider.notifier).setSnowfall(false);
    await tester.pump();
    expect(snow, findsNothing);
    expect(env.prefs.getBool('snowfall'), isFalse);
  });

  testWidgets('"animasyonları kaldır" açıksa kar yok', (tester) async {
    final env = await TestEnv.create();
    await env.prefs.setBool('snowfall', true);
    await env.prefs.setString('mapTheme', MapThemeId.winter.name);
    await pumpOverlay(tester, env, reduceMotion: true);
    expect(find.byKey(const Key('snowfall')), findsNothing);
  });

  test('tane aşağı iner, alttan çıkınca üstten girer, hep ekranda kalır', () {
    const f = SnowFlake(x: 0.5, y: 0.9, radius: 2, speed: 0.1, drift: 0.02, phase: 0);
    expect(f.at(0).dy, closeTo(0.9, 1e-9));
    expect(f.at(0.5).dy, closeTo(0.95, 1e-9));
    expect(f.at(2).dy, closeTo(0.1, 1e-9), reason: 'alttan çıkıp üstten girdi');
    for (var t = 0.0; t < 60; t += 0.7) {
      final p = f.at(t);
      expect(p.dx, inInclusiveRange(0, 1));
      expect(p.dy, inInclusiveRange(0, 1));
      expect((p.dx - 0.5).abs(), lessThanOrEqualTo(0.02 + 1e-9));
    }
  });

  testWidgets('Görünüm ayarında anahtar yalnız Kış ya da mevsimsel temada', (tester) async {
    final env = await TestEnv.create();
    late WidgetRef ref;
    await tester.pumpWidget(env.wrap(Consumer(builder: (context, r, _) {
      ref = r;
      return const Scaffold(body: SingleChildScrollView(child: AppearanceSetting()));
    })));
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('snowfall')), findsNothing);

    ref.read(settingsProvider.notifier).setSeasonalMap(true);
    await tester.pumpAndSettle();
    final tile = find.byKey(const Key('snowfall'));
    expect(tile, findsOneWidget);
    expect(find.text('Snowfall'), findsOneWidget);
    await tester.ensureVisible(tile);
    await tester.tap(tile);
    await tester.pumpAndSettle();
    expect(ref.read(settingsProvider).snowfall, isTrue);
  });
}
