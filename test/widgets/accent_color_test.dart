// D106: vurgu rengi — tema, Ayarlar'daki seçici, kalıcılık ve haritada kendi
// avatarımın halkası.
import 'dart:ui' as ui;

import 'package:arkada/app.dart';
import 'package:arkada/data/models/app_user.dart';
import 'package:arkada/features/auth/login_screen.dart';
import 'package:arkada/features/auth/sign_in_flow.dart' show linkSourceProvider;
import 'package:arkada/features/settings/settings_screen.dart';
import 'package:arkada/state/providers.dart';
import 'package:arkada/state/settings_controller.dart';
import 'package:arkada/widgets/avatar_renderer.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import 'helpers.dart';

/// WCAG bağıl parlaklık oranı.
double _contrast(Color a, Color b) {
  final la = a.computeLuminance();
  final lb = b.computeLuminance();
  return (la > lb ? la + 0.05 : lb + 0.05) / (la > lb ? lb + 0.05 : la + 0.05);
}

void main() {
  test('her vurgu renginde düğme yazısı okunaklı (açık ve koyu tema)', () {
    for (final a in AccentColor.values) {
      for (final b in Brightness.values) {
        final c = themeFor(b, a).colorScheme;
        expect(_contrast(c.primary, c.onPrimary), greaterThanOrEqualTo(4.5),
            reason: '$a $b: düğme');
        expect(_contrast(c.primaryContainer, c.onPrimaryContainer), greaterThanOrEqualTo(4.5),
            reason: '$a $b: tonal düğme');
      }
      // Seçicideki tik pastel dairenin üstünde.
      expect(_contrast(a.color, a.onColor), greaterThanOrEqualTo(4.5), reason: '$a: tik');
    }
  });

  test('varsayılan pembe; bilinmeyen kayıt pembeye düşer; temalar bir kez kurulur', () async {
    expect(AccentColor.parse(null), AccentColor.pink);
    expect(AccentColor.parse('neon'), AccentColor.pink);
    expect(AccentColor.parse('mint'), AccentColor.mint);
    expect(identical(themeFor(Brightness.light), arkadaLightTheme), isTrue);
    expect(identical(themeFor(Brightness.dark, AccentColor.sky), themeFor(Brightness.dark, AccentColor.sky)),
        isTrue);
    // Koyu temada düğme pastel tonun kendisi.
    expect(themeFor(Brightness.dark, AccentColor.mint).colorScheme.primary, AccentColor.mint.color);
    expect(themeFor(Brightness.light, AccentColor.mint).extension<AccentTheme>()!.accent,
        AccentColor.mint);
    // Pembe, önceki temanın birebir aynısı (E2E ve ekran görüntüleri değişmesin).
    expect(themeFor(Brightness.dark).colorScheme.onPrimary, const Color(0xFF3A1027));

    final env = await TestEnv.create();
    await env.prefs.setString('accent', 'lemon');
    final container = ProviderContainer(overrides: [
      backendProvider.overrideWithValue(env.backend),
      sharedPrefsProvider.overrideWithValue(env.prefs),
    ]);
    addTearDown(container.dispose);
    expect(container.read(settingsProvider).accent, AccentColor.lemon);
  });

  testWidgets('Ayarlar → Görünüm: daireye dokununca uygulama rengi değişir ve kalıcı',
      (tester) async {
    tester.view.physicalSize = const Size(1080, 2400);
    tester.view.devicePixelRatio = 2.625;
    addTearDown(tester.view.reset);
    final env = await TestEnv.create();
    await env.auth.signInWithEmail('demo@arkada.app', 'demo1234');
    final semantics = tester.ensureSemantics();
    await tester.pumpWidget(env.wrap(const SettingsScreen()));
    await tester.pumpAndSettle();

    Color primary() => Theme.of(tester.element(find.byType(SettingsScreen))).colorScheme.primary;
    final pinkPrimary = primary();
    final mint = find.byKey(const Key('accent-mint'));
    await tester.scrollUntilVisible(mint, 200, scrollable: find.byType(Scrollable).first);
    await tester.pumpAndSettle();
    // Her daire en az 48 dp dokunma alanı, adı okunur.
    for (final a in AccentColor.values) {
      final size = tester.getSize(find.byKey(Key('accent-${a.name}')));
      expect(size.width, greaterThanOrEqualTo(48));
      expect(size.height, greaterThanOrEqualTo(48));
    }
    expect(
      tester.getSemantics(find.byKey(const Key('accent-pink'))),
      matchesSemantics(
        label: 'Pink',
        isButton: true,
        hasSelectedState: true,
        isSelected: true,
        hasTapAction: true,
      ),
    );

    await tester.tap(mint);
    await tester.pumpAndSettle();
    expect(env.prefs.getString('accent'), 'mint');
    expect(primary(), isNot(pinkPrimary));
    expect(
      tester.getSemantics(mint),
      matchesSemantics(
        label: 'Mint',
        isButton: true,
        hasSelectedState: true,
        isSelected: true,
        hasTapAction: true,
      ),
    );
    semantics.dispose();
  });

  testWidgets('gerçek uygulama kabuğu kayıtlı vurgu rengiyle açılır (açık ve koyu)', (tester) async {
    final env = await TestEnv.create();
    await env.prefs.setString('accent', 'sky');
    await env.prefs.setString('themeMode', 'dark');
    await tester.pumpWidget(ProviderScope(
      overrides: [
        backendProvider.overrideWithValue(env.backend),
        sharedPrefsProvider.overrideWithValue(env.prefs),
        linkSourceProvider.overrideWithValue(env.links),
      ],
      child: const ArkadaApp(),
    ));
    await tester.pumpAndSettle();
    ThemeData theme() => Theme.of(tester.element(find.byType(LoginScreen)));
    expect(theme().colorScheme.primary, AccentColor.sky.color);
    final container = ProviderScope.containerOf(tester.element(find.byType(LoginScreen)));
    container.read(settingsProvider.notifier).setThemeMode(ThemeMode.light);
    await tester.pumpAndSettle();
    expect(theme().extension<AccentTheme>()!.accent, AccentColor.sky);
    expect(theme().colorScheme.primary, themeFor(Brightness.light, AccentColor.sky).colorScheme.primary);
  });

  testWidgets('kendi avatarımın halkası vurgu renginde, arkadaşınki beyaz', (tester) async {
    const user = AppUser(uid: 'u1', displayName: 'Ali Veli');
    Future<ui.Color> ringPixel({required bool highlight, Color? ring}) async {
      final png = (await tester.runAsync(() => AvatarRenderer.renderInDart(
            user,
            highlight: highlight,
            highlightColor: ring ?? AvatarRenderer.defaultHighlight,
          )))!;
      final image = (await tester.runAsync(() async {
        final codec = await ui.instantiateImageCodec(png);
        return (await codec.getNextFrame()).image;
      }))!;
      final bytes = (await tester.runAsync(() => image.toByteData()))!;
      // Halka: merkez (64, 60), yarıçap 50..56 → üstte (64, 7).
      const x = 64, y = 7;
      final i = (y * image.width + x) * 4;
      return ui.Color.fromARGB(
        bytes.getUint8(i + 3),
        bytes.getUint8(i),
        bytes.getUint8(i + 1),
        bytes.getUint8(i + 2),
      );
    }

    expect(await ringPixel(highlight: true, ring: AccentColor.mint.color), AccentColor.mint.color);
    expect(await ringPixel(highlight: true), AvatarRenderer.defaultHighlight);
    expect(await ringPixel(highlight: false, ring: AccentColor.mint.color), const Color(0xFFFFFFFF));
  });
}
