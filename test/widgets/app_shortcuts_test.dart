// D152: simgeye uzun basma kısayolları. Yön bildirimlerle aynı yoldan
// ("takeRoute") gelir; "ghost" kapalıysa süre seçimini açar, açıksa kapatır.
import 'package:arkada/core/location/location_source.dart';
import 'package:arkada/core/location/upload_policy.dart';
import 'package:arkada/features/map/home_map_screen.dart';
import 'package:arkada/features/meetups/meetups_screen.dart';
import 'package:arkada/state/event_alerts.dart';
import 'package:arkada/state/providers.dart';
import 'package:arkada/state/settings_controller.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:maplibre_gl/maplibre_gl.dart' hide LocationSource;
import 'package:material_ui/material_ui.dart';

import '../state/event_alerts_test.dart' show FakeAlerts;
import '../state/location_tracker_test.dart' show setLifecycle;
import 'fake_map_platform.dart';
import 'helpers.dart';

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

Future<void> _settle(WidgetTester tester, {int rounds = 12}) async {
  for (var i = 0; i < rounds; i++) {
    await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 20)));
    await tester.pump(const Duration(milliseconds: 100));
  }
}

void main() {
  Future<(TestEnv, FakeAlerts)> open(WidgetTester tester, String route) async {
    tester.view.physicalSize = const Size(1080, 2400);
    tester.view.devicePixelRatio = 2.625;
    addTearDown(tester.view.reset);
    final previousMap = MapLibrePlatform.createInstance;
    MapLibrePlatform.createInstance = FakeMapPlatform.new;
    addTearDown(() => MapLibrePlatform.createInstance = previousMap);
    final env = await TestEnv.create();
    await env.prefs.setBool('onboardingDone', true);
    await env.auth.signInWithEmail('demo@arkada.app', 'demo1234');
    final alerts = FakeAlerts()..route = route;
    await tester.pumpWidget(env.wrap(
      const HomeMapScreen(),
      overrides: [
        locationSourceProvider.overrideWithValue(_QuietLocation()),
        localAlertsProvider.overrideWithValue(alerts),
      ],
    ));
    await _settle(tester);
    return (env, alerts);
  }

  testWidgets('"ghost": hayalet mod kapalıyken süre seçimi açılır, seçilince açılır',
      (tester) async {
    await open(tester, 'ghost');
    expect(find.byKey(const Key('ghost-duration-sheet')), findsOneWidget);
    await tester.tap(find.byKey(const Key('ghost-for-hour')));
    await _settle(tester);
    final container = ProviderScope.containerOf(tester.element(find.byType(HomeMapScreen)));
    final settings = container.read(settingsProvider);
    expect(settings.ghostMode, isTrue);
    expect(settings.ghostUntil, isNotNull);
  });

  testWidgets('"ghost": hayalet mod açıkken kısayol kapatır ve söyler', (tester) async {
    final (_, alerts) = await open(tester, '');
    final container = ProviderScope.containerOf(tester.element(find.byType(HomeMapScreen)));
    container.read(settingsProvider.notifier).setGhostMode(true);
    await _settle(tester, rounds: 4);
    alerts.route = 'ghost';
    // Uygulama öne gelince yön yeniden sorulur.
    for (final s in [
      AppLifecycleState.inactive,
      AppLifecycleState.hidden,
      AppLifecycleState.paused,
      AppLifecycleState.hidden,
      AppLifecycleState.inactive,
      AppLifecycleState.resumed,
    ]) {
      await setLifecycle(s);
    }
    await _settle(tester);
    expect(container.read(settingsProvider).ghostMode, isFalse);
    expect(find.byKey(const Key('ghost-off-snack')), findsOneWidget);
    expect(find.byKey(const Key('ghost-duration-sheet')), findsNothing);
  });

  testWidgets('"meetups": buluşmalar ekranı açılır', (tester) async {
    await open(tester, 'meetups');
    expect(find.byType(MeetupsScreen), findsOneWidget);
  });
}
