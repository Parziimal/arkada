import 'package:arkada_takip/core/location/location_source.dart';
import 'package:arkada_takip/core/location/upload_policy.dart';
import 'package:arkada_takip/features/map/home_map_screen.dart';
import 'package:arkada_takip/features/settings/settings_screen.dart';
import 'package:arkada_takip/features/settings/visibility_screen.dart';
import 'package:arkada_takip/state/providers.dart';
import 'package:arkada_takip/state/viewer_watch.dart';
import 'package:cloud_firestore/cloud_firestore.dart' show Timestamp;
import 'package:flutter/foundation.dart';
import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:maplibre_gl/maplibre_gl.dart' hide LocationSource;

import 'helpers.dart';

class _Location implements LocationSource {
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

Future<void> _settle(WidgetTester tester, {int rounds = 20}) async {
  for (var i = 0; i < rounds; i++) {
    await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 20)));
    await tester.pump(const Duration(milliseconds: 100));
  }
}

/// D71: konumunu görmeye başlayan biri haritada bildirilir; "Konumumu kimler
/// görüyor" ekranında "Yeni" etiketiyle görünür.
void main() {
  setUp(rootBundle.clear);

  late DateTime now;

  Future<TestEnv> openHome(WidgetTester tester) async {
    tester.view.physicalSize = const Size(1080, 2400);
    tester.view.devicePixelRatio = 2.625;
    addTearDown(tester.view.reset);
    final previousMap = MapLibrePlatform.createInstance;
    MapLibrePlatform.createInstance = _NoMap.new;
    addTearDown(() => MapLibrePlatform.createInstance = previousMap);
    now = DateTime.now();
    final env = await TestEnv.create();
    await env.prefs.setBool('onboardingDone', true);
    await env.auth.signInWithEmail('demo@arkada.app', 'demo1234');
    await tester.pumpWidget(env.wrap(
      const HomeMapScreen(),
      overrides: [
        locationSourceProvider.overrideWithValue(_Location()),
        viewerClockProvider.overrideWithValue(() => now),
      ],
    ));
    await _settle(tester);
    return env;
  }

  Future<void> befriend(TestEnv env, String uid, {int minutes = 1}) =>
      env.db.doc('users/u_demo/friends/$uid').set({
        'since': Timestamp.fromDate(now.add(Duration(minutes: minutes))),
        'shareLocation': true,
      });

  testWidgets('ilk açılışta mevcut arkadaşlar için uyarı yok', (tester) async {
    await openHome(tester);
    expect(find.byKey(const Key('viewer-notice-new')), findsNothing);
    expect(find.byKey(const Key('viewer-notice-reminder')), findsNothing);
  });

  testWidgets('yeni izleyici şeritte; dokununca kim görüyor ekranı "Yeni" etiketiyle açılır',
      (tester) async {
    final env = await openHome(tester);
    await befriend(env, 'u_deniz');
    await _settle(tester);

    final pill = find.byKey(const Key('viewer-notice-new'));
    expect(pill, findsOneWidget);
    expect(find.text('👀 Deniz Koç can now see your location'), findsOneWidget);
    // Dokunma hedefleri en az 48 dp (D57).
    expect(tester.getSize(pill).height, greaterThanOrEqualTo(48));
    expect(tester.getSize(find.byKey(const Key('viewer-notice-dismiss'))).height,
        greaterThanOrEqualTo(48));

    await tester.tap(find.byKey(const Key('viewer-notice-open')));
    await _settle(tester, rounds: 6);
    expect(find.byType(VisibilityScreen), findsOneWidget);
    expect(find.byKey(const Key('viewer-new-u_deniz')), findsOneWidget);
    expect(find.byKey(const Key('viewer-new-u_ayse')), findsNothing);
    expect(find.textContaining('added '), findsWidgets);

    await tester.pageBack();
    await _settle(tester, rounds: 6);
    expect(pill, findsNothing, reason: 'ekrana bakınca onaylanmış sayılır');
  });

  testWidgets('birden çok yeni izleyici tek şeritte; ✕ kapatır, bir hafta sonra hatırlatır',
      (tester) async {
    final env = await openHome(tester);
    await befriend(env, 'u_deniz');
    await befriend(env, 'u_burak', minutes: 2);
    await _settle(tester);
    // En yeni başta.
    expect(find.text('👀 Burak Aydın and Deniz Koç can now see your location'), findsOneWidget);

    await tester.tap(find.byKey(const Key('viewer-notice-dismiss')));
    await _settle(tester, rounds: 4);
    expect(find.byKey(const Key('viewer-notice-new')), findsNothing);
    expect(find.byKey(const Key('viewer-notice-reminder')), findsNothing);

    // Bir hafta sonra uygulamaya dönülünce.
    now = now.add(ViewerWatch.followUpAfter);
    final container = ProviderScope.containerOf(tester.element(find.byType(HomeMapScreen)));
    container.invalidate(viewerWatchProvider);
    await _settle(tester, rounds: 4);
    // Ayşe, Mehmet, Zeynep, Can, Elif, Selin + Deniz, Burak.
    expect(find.byKey(const Key('viewer-notice-reminder')), findsOneWidget);
    expect(find.text('🔒 8 people can see your location · review'), findsOneWidget);

    await tester.tap(find.byKey(const Key('viewer-notice-open')));
    await _settle(tester, rounds: 6);
    expect(find.byType(VisibilityScreen), findsOneWidget);
    expect(find.byKey(const Key('viewer-new-u_deniz')), findsNothing);
    await tester.pageBack();
    await _settle(tester, rounds: 6);
    expect(find.byKey(const Key('viewer-notice-reminder')), findsNothing);
  });

  testWidgets('ayarlarda kaç kişinin gördüğü yazar; hayalet modda kimse', (tester) async {
    final env = await TestEnv.create();
    await env.auth.signInWithEmail('demo@arkada.app', 'demo1234');
    await tester.pumpWidget(env.wrap(
      const SettingsScreen(),
      overrides: [locationSourceProvider.overrideWithValue(_Location())],
    ));
    await _settle(tester, rounds: 8);
    final tile = find.byKey(const Key('who-sees-me'));
    // Ayşe, Mehmet, Zeynep, Can, Elif, Selin (Selin benden gizliyor ama ben
    // onunla paylaşıyorum).
    expect(find.descendant(of: tile, matching: find.text('6 people')), findsOneWidget);

    await tester.tap(find.byKey(const Key('ghost-switch')));
    await _settle(tester, rounds: 4);
    expect(find.descendant(of: tile, matching: find.text('Nobody')), findsOneWidget);
  });
}
