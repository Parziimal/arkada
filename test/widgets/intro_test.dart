import 'package:arkada/app.dart';
import 'package:arkada/features/auth/login_screen.dart';
import 'package:arkada/features/onboarding/intro_screen.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';

import 'helpers.dart';

/// Çizimler sürekli oynadığı için pumpAndSettle yerine sabit süre.
Future<void> _settle(WidgetTester t) async {
  for (var i = 0; i < 8; i++) {
    await t.pump(const Duration(milliseconds: 100));
  }
}

Future<void> _tap(WidgetTester t, String key) async {
  await t.tap(find.byKey(Key(key)));
  await _settle(t);
}

void main() {
  testWidgets('ilk açılış: karşılama → İleri ×3 → Başla → giriş; bir daha gösterilmez',
      (tester) async {
    final env = await TestEnv.create(intro: true);
    await tester.pumpWidget(env.wrap(const AuthGate()));
    await _settle(tester);
    expect(find.byType(IntroScreen), findsOneWidget);
    expect(find.byType(LoginScreen), findsNothing);
    expect(find.text('Your friends on the map'), findsOneWidget);
    expect(find.bySemanticsLabel('Page 1 of 4'), findsOneWidget);

    await _tap(tester, 'intro-next');
    expect(find.text("You're in control"), findsOneWidget);
    await _tap(tester, 'intro-next');
    expect(find.text('Meet up'), findsOneWidget);
    await _tap(tester, 'intro-next');
    expect(find.text('Ready?'), findsOneWidget);
    expect(find.bySemanticsLabel('Page 4 of 4'), findsOneWidget);
    // Son sayfada "Atla" yok, düğme "Başlayalım".
    // (Yer tutar ama görünmez ve dokunulamaz.)
    expect(find.text('Skip').hitTestable(), findsNothing);
    expect(find.text('Get started'), findsOneWidget);
    expect(env.prefs.getBool('introSeen'), isNull);

    await _tap(tester, 'intro-next');
    expect(find.byType(LoginScreen), findsOneWidget);
    expect(find.byType(IntroScreen), findsNothing);
    expect(env.prefs.getBool('introSeen'), isTrue);

    // Uygulama yeniden açılınca doğrudan giriş.
    await tester.pumpWidget(const SizedBox());
    await tester.pumpWidget(env.wrap(const AuthGate()));
    await _settle(tester);
    expect(find.byType(LoginScreen), findsOneWidget);
  });

  testWidgets('Atla: ilk sayfadan doğrudan girişe', (tester) async {
    final env = await TestEnv.create(intro: true);
    await tester.pumpWidget(env.wrap(const AuthGate()));
    await _settle(tester);
    await _tap(tester, 'intro-skip');
    expect(find.byType(LoginScreen), findsOneWidget);
    expect(env.prefs.getBool('introSeen'), isTrue);
  });

  testWidgets('sayfalar parmakla kaydırılır', (tester) async {
    final env = await TestEnv.create(intro: true);
    await tester.pumpWidget(env.wrap(const AuthGate()));
    await _settle(tester);
    await tester.fling(find.byKey(const Key('intro-pages')), const Offset(-400, 0), 1500);
    await _settle(tester);
    expect(find.text("You're in control"), findsOneWidget);
    expect(find.bySemanticsLabel('Page 2 of 4'), findsOneWidget);
  });

  testWidgets('Türkçe metinler ve dil anahtarı', (tester) async {
    final env = await TestEnv.create(locale: 'tr', intro: true);
    await tester.pumpWidget(env.wrap(const AuthGate()));
    await _settle(tester);
    expect(find.text('Arkadaşların haritada'), findsOneWidget);
    expect(find.text('Atla'), findsOneWidget);
    expect(find.text('İleri'), findsOneWidget);
    await tester.tap(find.text('EN'));
    await _settle(tester);
    expect(env.prefs.getString('locale'), 'en');
  });

  testWidgets('güncelleyen eski kullanıcı (izin akışı bitmiş) karşılamayı görmez',
      (tester) async {
    final base = await TestEnv.create(intro: true);
    await base.prefs.setBool('onboardingDone', true);
    await tester.pumpWidget(base.wrap(const AuthGate()));
    await _settle(tester);
    expect(find.byType(LoginScreen), findsOneWidget);
    expect(find.byType(IntroScreen), findsNothing);
  });

  testWidgets('oturum açıkken karşılama gösterilmez', (tester) async {
    final env = await TestEnv.create(intro: true);
    await env.auth.signInWithEmail('demo@arkada.app', 'demo1234');
    await tester.pumpWidget(env.wrap(const AuthGate()));
    await _settle(tester);
    expect(find.byType(IntroScreen), findsNothing);
  });

  testWidgets('hareketi azalt: çizimler durur (pumpAndSettle biter)', (tester) async {
    final env = await TestEnv.create(intro: true);
    await tester.pumpWidget(env.wrap(Builder(
      builder: (c) => MediaQuery(
        data: MediaQuery.of(c).copyWith(disableAnimations: true),
        child: const IntroScreen(),
      ),
    )));
    await tester.pumpAndSettle();
    expect(find.text('Your friends on the map'), findsOneWidget);
  });

  // Küçük telefon, %200 yazı, yatay ekran: taşma yok (D64, D70).
  for (final (name, size, scale) in [
    ('küçük ekran ×2 yazı', const Size(320, 568), 2.0),
    ('yatay', const Size(800, 360), 1.0),
    ('yatay ×2 yazı', const Size(800, 360), 2.0),
  ]) {
    testWidgets('düzen: $name, tüm sayfalar', (tester) async {
      tester.view.physicalSize = size * 2;
      tester.view.devicePixelRatio = 2;
      tester.platformDispatcher.textScaleFactorTestValue = scale;
      addTearDown(tester.view.reset);
      addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
      final env = await TestEnv.create(intro: true);
      for (var p = 0; p < IntroScreen.pageCount; p++) {
        await tester.pumpWidget(const SizedBox());
        await tester.pumpWidget(env.wrap(IntroScreen(initialPage: p)));
        await _settle(tester);
        expect(tester.takeException(), isNull, reason: 'sayfa ${p + 1}');
        // Asıl düğme ekranda.
        final r = tester.getRect(find.byKey(const Key('intro-next')));
        expect(r.bottom, lessThanOrEqualTo(size.height), reason: 'sayfa ${p + 1}');
      }
    });
  }
}
