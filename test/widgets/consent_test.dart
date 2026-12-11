import 'dart:io';

import 'package:arkada_takip/app.dart';
import 'package:arkada_takip/data/repositories/consent_repository.dart';
import 'package:arkada_takip/features/auth/login_screen.dart';
import 'package:arkada_takip/features/auth/profile_setup_screen.dart';
import 'package:arkada_takip/features/legal/consent_screen.dart';
import 'package:arkada_takip/features/legal/privacy_policy_screen.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'helpers.dart';

FilledButton _continueButton(WidgetTester tester) =>
    tester.widget<FilledButton>(find.byKey(const Key('consent-continue')));

void main() {
  testWidgets('açık rıza: üç kutu da işaretlenmeden devam edilemez; onay kaydedilir', (tester) async {
    final env = await TestEnv.create();
    await signInByLink(env.auth, 'yeni@x.com');
    final uid = env.auth.currentUser!.uid;
    await tester.pumpWidget(env.wrap(const AuthGate()));
    await tester.pumpAndSettle();

    // Profil kurulumundan önce rıza ekranı gelir.
    expect(find.byType(ConsentScreen), findsOneWidget);
    expect(find.byType(ProfileSetupScreen), findsNothing);
    expect(_continueButton(tester).onPressed, isNull);

    await tester.tap(find.byKey(const Key('consent-age')));
    await tester.pumpAndSettle();
    expect(_continueButton(tester).onPressed, isNull);

    await tester.tap(find.byKey(const Key('consent-accept')));
    await tester.pumpAndSettle();
    // Kullanım koşulları ayrı bir kutu (D68).
    expect(_continueButton(tester).onPressed, isNull);

    await tester.tap(find.byKey(const Key('consent-terms')));
    await tester.pumpAndSettle();
    expect(_continueButton(tester).onPressed, isNotNull);

    await tester.tap(find.byKey(const Key('consent-continue')));
    await tester.pumpAndSettle();

    final d = (await env.db.doc('users/$uid/private/consent').get()).data()!;
    expect(d['version'], ConsentRepository.currentVersion);
    expect(d['ageConfirmed'], isTrue);
    expect(d['termsAccepted'], isTrue);
    expect(d['locale'], 'en');
    expect(find.byType(ConsentScreen), findsNothing);
    expect(find.byType(ProfileSetupScreen), findsOneWidget);
  });

  testWidgets('açık rıza: kabul etmiyorum → çıkış yapılır, kayıt yazılmaz', (tester) async {
    final env = await TestEnv.create();
    await env.auth.signInWithEmail('demo@arkada.app', 'demo1234');
    await tester.pumpWidget(env.wrap(const AuthGate()));
    await tester.pumpAndSettle();
    expect(find.byType(ConsentScreen), findsOneWidget);

    await tester.tap(find.byKey(const Key('consent-decline')));
    await tester.pumpAndSettle();

    expect(env.auth.currentUser, isNull);
    expect(find.byType(LoginScreen), findsOneWidget);
    expect((await env.db.doc('users/u_demo/private/consent').get()).exists, isFalse);
  });

  testWidgets('hesap değişince önceki kişinin onayı yeni kişiye geçmez', (tester) async {
    final env = await TestEnv.create();
    // A onaylıyor (profili yok → profil kurulumu).
    await signInByLink(env.auth, 'a@x.com');
    final a = env.auth.currentUser!.uid;
    await env.db
        .doc('users/$a/private/consent')
        .set({'version': ConsentRepository.currentVersion});
    await tester.pumpWidget(env.wrap(const AuthGate()));
    await tester.pumpAndSettle();
    expect(find.byType(ProfileSetupScreen), findsOneWidget);

    // A çıkıyor, B giriyor: B hiç onaylamadı.
    await env.auth.signOut();
    await tester.pumpAndSettle();
    await signInByLink(env.auth, 'b@x.com');
    // İlk karede bile B'ye profil/harita gösterilmemeli.
    for (var i = 0; i < 5; i++) {
      await tester.pump();
      expect(find.byType(ProfileSetupScreen), findsNothing, reason: 'kare $i');
    }
    await tester.pumpAndSettle();
    expect(find.byType(ConsentScreen), findsOneWidget);
  });

  testWidgets('metin değişince (eski sürüm onayı) rıza yeniden istenir', (tester) async {
    final env = await TestEnv.create();
    await env.auth.signInWithEmail('demo@arkada.app', 'demo1234');
    await env.db
        .doc('users/u_demo/private/consent')
        .set({'version': ConsentRepository.currentVersion - 1});
    await tester.pumpWidget(env.wrap(const AuthGate()));
    await tester.pumpAndSettle();
    expect(find.byType(ConsentScreen), findsOneWidget);
    // Yeni metin yer aramanın Photon'a gittiğini söylüyor; kullanım koşulları
    // kutusu ve bağlantısı var (D68).
    expect(find.textContaining('Photon'), findsOneWidget);
    expect(find.byKey(const Key('consent-terms')), findsOneWidget);
    await tester.ensureVisible(find.byKey(const Key('consent-terms-link')));
    await tester.tap(find.byKey(const Key('consent-terms-link')));
    await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 200)));
    await tester.pumpAndSettle();
    expect(find.byType(TermsScreen), findsOneWidget);
    expect(find.text('Terms of Use'), findsOneWidget);
  });

  testWidgets('gizlilik politikası uygulamada açılır; iletişim yer tutucusu dolar', (tester) async {
    final env = await TestEnv.create(locale: 'tr');
    await tester.pumpWidget(env.wrap(const PrivacyPolicyScreen(), locale: 'tr'));
    await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 200)));
    await tester.pumpAndSettle();

    expect(find.text('Gizlilik Politikası ve Aydınlatma Metni'), findsOneWidget);
    expect(find.textContaining('{{contact}}', findRichText: true), findsNothing);
    expect(
      find.textContaining('mağaza sayfasındaki geliştirici', findRichText: true),
      findsWidgets,
    );
  });

  testWidgets('kullanım koşulları uygulamada açılır (D68)', (tester) async {
    final env = await TestEnv.create(locale: 'tr');
    await tester.pumpWidget(env.wrap(const TermsScreen(), locale: 'tr'));
    await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 200)));
    await tester.pumpAndSettle();
    expect(find.text('Kullanım Koşulları'), findsOneWidget);
    expect(find.textContaining('{{contact}}', findRichText: true), findsNothing);
    await tester.scrollUntilVisible(
      find.textContaining('ısrarlı takip', findRichText: true),
      300,
      scrollable: find.descendant(
        of: find.byKey(const Key('terms-text')),
        matching: find.byType(Scrollable),
      ),
    );
    expect(find.textContaining('ısrarlı takip', findRichText: true), findsOneWidget);
  });

  test('yasal metinlerin Türkçe ve İngilizcesi aynı bölümlere sahip', () {
    for (final doc in ['privacy', 'terms']) {
      List<String> sections(String code) => File('assets/legal/${doc}_$code.md')
          .readAsLinesSync()
          .where((l) => l.startsWith('## '))
          .map((l) => l.split('.').first)
          .toList();
      expect(sections('tr'), sections('en'), reason: doc);
      expect(sections('tr'), isNotEmpty);
      for (final code in ['tr', 'en']) {
        final text = File('assets/legal/${doc}_$code.md').readAsStringSync();
        expect(RegExp(r'\{\{(\w+)\}\}').allMatches(text).map((m) => m[1]).toSet(),
            {'contact'}, reason: '$doc $code: yalnız {{contact}} yer tutucusu');
      }
    }
  });
}
