import 'dart:convert';

import 'package:arkada/core/geo/geo.dart';
import 'package:arkada/core/location/location_source.dart';
import 'package:arkada/core/location/day_history.dart';
import 'package:arkada/core/location/upload_policy.dart';
import 'package:arkada/features/auth/login_screen.dart';
import 'package:arkada/features/friends/friends_screen.dart';
import 'package:arkada/features/settings/account_actions.dart';
import 'package:arkada/features/settings/language_toggle.dart';
import 'package:arkada/features/settings/settings_screen.dart';
import 'package:arkada/features/settings/visibility_screen.dart';
import 'package:arkada/state/day_history.dart';
import 'package:arkada/state/places.dart';
import 'package:arkada/state/providers.dart';
import 'package:material_ui/material_ui.dart';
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
  Future<void> openLocationSettings() async {}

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
    expect(find.byKey(const Key('login-continue')), findsOneWidget);
    await tester.scrollUntilVisible(
      find.byKey(const Key('demo-u_demo')),
      200,
      scrollable: find.byType(Scrollable).first,
    );
    await tester.tap(find.byKey(const Key('demo-u_demo')));
    await tester.pumpAndSettle();
    expect(env.auth.currentUser?.uid, 'u_demo');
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
    // Uzun ekran: altı arkadaşın hepsi (yalnız semt kutusuyla, D110) sığsın.
    tester.view.physicalSize = const Size(2400, 7200);
    addTearDown(tester.view.reset);
    final env = await TestEnv.create();
    await env.auth.signInWithEmail('demo@arkada.app', 'demo1234');
    await tester.pumpWidget(env.wrap(const VisibilityScreen()));
    await tester.pumpAndSettle();
    expect(find.byType(SwitchListTile), findsNWidgets(6));
    await tester.tap(find.byKey(const Key('share-u_ayse')));
    await tester.pumpAndSettle();
    final doc = await env.db.doc('users/u_demo/friends/u_ayse').get();
    expect(doc.data()!['shareLocation'], isFalse);
    // Alt satırda eklenme tarihi de var (D71).
    expect(find.textContaining(RegExp(r'^Hidden from them · added ')), findsOneWidget);
  });

  testWidgets('verilerimi indir: JSON dosyası paylaşım menüsüne gider (D104)', (tester) async {
    final env = await TestEnv.create(locale: 'tr');
    await env.auth.signInWithEmail('demo@arkada.app', 'demo1234');
    final shared = <(String, String)>[];
    await tester.pumpWidget(env.wrap(
      const SettingsScreen(),
      overrides: [
        locationSourceProvider.overrideWithValue(_QuietLocationSource()),
        shareJsonFileProvider.overrideWithValue((name, json) async => shared.add((name, json))),
      ],
    ));
    await tester.pumpAndSettle();
    final tile = find.byKey(const Key('export-data'));
    await tester.scrollUntilVisible(tile, 200, scrollable: find.byType(Scrollable).first);
    await tester.ensureVisible(tile);
    await tester.pumpAndSettle();
    expect(find.text('Verilerimi indir'), findsOneWidget);
    await tester.tap(tile);
    await tester.pumpAndSettle();

    expect(shared, hasLength(1));
    final (name, text) = shared.single;
    expect(name, matches(RegExp(r'^arkada-verilerim-\d{4}-\d{2}-\d{2}\.json$')));
    final json = jsonDecode(text) as Map<String, dynamic>;
    expect(json['account']['uid'], 'u_demo');
    expect(json['profile']['displayName'], 'Demo Kullanıcı');
    expect((json['friends'] as List).map((f) => f['id']), containsAll(['u_ayse', 'u_mehmet', 'u_zeynep']));
    expect((json['meetups'] as List).map((m) => m['id']), contains('m_kahve'));
    expect(find.byKey(const Key('export-failed')), findsNothing);
  });

  testWidgets('hesabımı sil: onaydan sonra bütün veriler ve hesap silinir', (tester) async {
    final env = await TestEnv.create();
    await env.auth.signInWithEmail('demo@arkada.app', 'demo1234');
    // Telefonda kalanlar da gitmeli: yerler (D111), "Bugün" geçmişi (D115).
    await env.prefs.setString(MyPlaces.keyFor('u_demo'), '{"home":[41,29]}');
    await env.prefs.setBool(DayHistoryNotifier.onKey('u_demo'), true);
    final day = DayHistoryNotifier.dayPrefix('u_demo') + DayHistory.dayKey(DateTime.now());
    await env.prefs.setString(day, '1765700000,41.00000,29.00000');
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
    // Tembel listede kurulmuş olması ekranda olduğu anlamına gelmez.
    await tester.ensureVisible(tile);
    await tester.pumpAndSettle();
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
    expect(env.prefs.getString(MyPlaces.keyFor('u_demo')), isNull);
    expect(env.prefs.getBool(DayHistoryNotifier.onKey('u_demo')), isNull);
    expect(env.prefs.getString(day), isNull);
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
