import 'package:arkada_takip/core/geo/geo.dart';
import 'package:arkada_takip/core/location/location_source.dart';
import 'package:arkada_takip/core/location/upload_policy.dart';
import 'package:arkada_takip/features/auth/login_screen.dart';
import 'package:arkada_takip/features/friends/friends_screen.dart';
import 'package:arkada_takip/features/settings/language_toggle.dart';
import 'package:arkada_takip/features/settings/settings_screen.dart';
import 'package:arkada_takip/features/settings/visibility_screen.dart';
import 'package:arkada_takip/state/providers.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'helpers.dart';

class _QuietLocationSource implements LocationSource {
  @override
  Future<LocationAccess> checkAccess() async => LocationAccess.whileInUse;

  @override
  Future<LocationAccess> requestAccess({bool background = false}) async =>
      LocationAccess.whileInUse;

  @override
  Future<void> openSettings() async {}

  @override
  Future<LocationSample?> current() async =>
      LocationSample(point: const GeoPoint(40.98, 29.03), time: DateTime.now());

  @override
  Stream<LocationSample> samples({
    required bool background,
    required int distanceFilterM,
    required String notificationTitle,
    required String notificationText,
  }) =>
      const Stream.empty();
}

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

  testWidgets('giriş ekranı: şifremi unuttum', (tester) async {
    final env = await TestEnv.create();
    await tester.pumpWidget(env.wrap(const LoginScreen()));
    await tester.pumpAndSettle();
    final forgot = find.byKey(const Key('forgot-password'));
    await tester.ensureVisible(forgot);
    await tester.tap(forgot);
    await tester.pumpAndSettle();
    expect(find.text('Enter your email address first.'), findsOneWidget);

    await tester.enterText(find.byType(TextField).at(0), 'demo@arkada.app');
    await tester.ensureVisible(forgot);
    await tester.tap(forgot);
    await tester.pumpAndSettle();
    expect(find.textContaining('password reset link'), findsOneWidget);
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

  testWidgets('hesabımı sil: onaydan sonra bütün veriler ve hesap silinir', (tester) async {
    final env = await TestEnv.create();
    await env.auth.signInWithEmail('demo@arkada.app', 'demo1234');
    await tester.pumpWidget(env.wrap(
      const SettingsScreen(),
      overrides: [locationSourceProvider.overrideWithValue(_QuietLocationSource())],
    ));
    await tester.pumpAndSettle();
    // Demo hesabının e-postası doğrulanmış sayılır: uyarı yok.
    expect(find.byKey(const Key('email-not-verified')), findsNothing);
    expect(find.text('demo@arkada.app'), findsOneWidget);

    final tile = find.byKey(const Key('delete-account'));
    await tester.scrollUntilVisible(tile, 200, scrollable: find.byType(Scrollable).first);
    await tester.tap(tile);
    await tester.pumpAndSettle();
    expect(find.text('Delete your account?'), findsOneWidget);
    // Vazgeç: hiçbir şey silinmez.
    await tester.tap(find.text('Cancel'));
    await tester.pumpAndSettle();
    expect((await env.db.doc('users/u_demo').get()).exists, isTrue);

    await tester.tap(tile);
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('confirm-delete-account')));
    await tester.pumpAndSettle();

    expect(env.auth.currentUser, isNull);
    expect(find.text('Your account has been deleted.'), findsOneWidget);
    expect((await env.db.doc('users/u_demo').get()).exists, isFalse);
    final friendSides = await env.db.collection('users/u_ayse/friends').get();
    expect(friendSides.docs.map((d) => d.id), isNot(contains('u_demo')));
    final requests = await env.db.collection('friendRequests').get();
    expect(requests.docs.where((d) => d.id.contains('u_demo')), isEmpty);
    // Aynı e-postayla tekrar giriş yapılamaz (hesap silindi).
    expect(
      () => env.auth.signInWithEmail('demo@arkada.app', 'demo1234'),
      throwsA(anything),
    );
  });
}
