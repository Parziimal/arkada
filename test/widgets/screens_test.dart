import 'package:arkada_takip/features/auth/login_screen.dart';
import 'package:arkada_takip/features/friends/friends_screen.dart';
import 'package:arkada_takip/features/settings/language_toggle.dart';
import 'package:arkada_takip/features/settings/visibility_screen.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'helpers.dart';

void main() {
  testWidgets('giriş ekranı: demo hesabına dokununca oturum açılır', (tester) async {
    final env = await TestEnv.create();
    await tester.pumpWidget(env.wrap(const LoginScreen()));
    await tester.pumpAndSettle();
    expect(find.text('Sign in'), findsWidgets);
    await tester.scrollUntilVisible(
      find.byKey(const Key('demo-u_demo')),
      200,
      scrollable: find.byType(Scrollable).first,
    );
    await tester.tap(find.byKey(const Key('demo-u_demo')));
    await tester.pumpAndSettle();
    expect(env.auth.currentUser?.uid, 'u_demo');
  });

  testWidgets('giriş ekranı: yanlış şifre hata gösterir', (tester) async {
    final env = await TestEnv.create();
    await tester.pumpWidget(env.wrap(const LoginScreen()));
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextField).at(0), 'demo@arkada.app');
    await tester.enterText(find.byType(TextField).at(1), 'yanlis');
    await tester.tap(find.widgetWithText(FilledButton, 'Sign in'));
    await tester.pumpAndSettle();
    expect(find.text('Email or password is wrong.'), findsOneWidget);
  });

  testWidgets('dil TR ↔ EN değişir', (tester) async {
    final env = await TestEnv.create();
    await tester.pumpWidget(env.wrap(const LoginScreen()));
    await tester.pumpAndSettle();
    await tester.tap(find.descendant(
      of: find.byType(LanguageToggle),
      matching: find.text('TR'),
    ));
    await tester.pumpAndSettle();
    expect(env.prefs.getString('locale'), 'tr');
  });

  testWidgets('arkadaşlar: gelen isteği kabul et', (tester) async {
    final env = await TestEnv.create();
    await env.auth.signInWithEmail('demo@arkada.app', 'demo1234');
    await tester.pumpWidget(env.wrap(const FriendsScreen()));
    await tester.pumpAndSettle();
    expect(find.text('Friend requests'), findsOneWidget);
    expect(find.text('Deniz Koç'), findsOneWidget);
    await tester.tap(find.byKey(const Key('accept-u_deniz')));
    await tester.pumpAndSettle();
    final doc = await env.db.doc('users/u_demo/friends/u_deniz').get();
    expect(doc.exists, isTrue);
    expect(find.text('Friend requests'), findsNothing);
  });

  testWidgets('konumumu kimler görüyor: tek kişiye kapat', (tester) async {
    final env = await TestEnv.create();
    await env.auth.signInWithEmail('demo@arkada.app', 'demo1234');
    await tester.pumpWidget(env.wrap(const VisibilityScreen()));
    await tester.pumpAndSettle();
    expect(find.byType(SwitchListTile), findsNWidgets(6));
    await tester.tap(find.byKey(const Key('share-u_ayse')));
    await tester.pumpAndSettle();
    final doc = await env.db.doc('users/u_demo/friends/u_ayse').get();
    expect(doc.data()!['shareLocation'], isFalse);
    expect(find.text('Hidden from them'), findsOneWidget);
  });
}
