// D92: ekran okuyucu açıkken haritadan listeye tek dokunuş; buluşma
// satırlarında uzaklık ve yön.
import 'package:arkada/core/geo/geo.dart';
import 'package:arkada/core/location/location_source.dart';
import 'package:arkada/core/location/upload_policy.dart';
import 'package:arkada/features/friends/friends_screen.dart';
import 'package:arkada/features/map/home_map_screen.dart';
import 'package:arkada/features/meetups/meetups_screen.dart';
import 'package:arkada/state/location_tracker.dart';
import 'package:arkada/state/providers.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:maplibre_gl/maplibre_gl.dart' hide LocationSource;

import 'helpers.dart';
import 'fake_map_platform.dart';

/// Konum izni var; konumum sabit bir noktada.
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

/// Konumum sabit; buluşma listesi takibi kendisi başlatmaz (harita başlatır).
class _FixedTracker extends LocationTracker {
  _FixedTracker(this.point);

  final GeoPoint point;

  @override
  TrackerState build() => TrackerState(me: LocationSample(point: point, time: DateTime.now()));
}

Future<void> _settle(WidgetTester tester, {int rounds = 20}) async {
  for (var i = 0; i < rounds; i++) {
    await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 20)));
    await tester.pump(const Duration(milliseconds: 100));
  }
}

const _compass = ['north', 'east', 'south', 'west'];

void main() {
  setUp(rootBundle.clear);

  Future<(TestEnv, WidgetRef)> open(
    WidgetTester tester,
    Widget screen, {
    required bool screenReader,
    bool fixedTracker = false,
  }) async {
    tester.view.physicalSize = const Size(1080, 2400);
    tester.view.devicePixelRatio = 2.625;
    addTearDown(tester.view.reset);
    tester.platformDispatcher.accessibilityFeaturesTestValue =
        FakeAccessibilityFeatures(accessibleNavigation: screenReader);
    addTearDown(tester.platformDispatcher.clearAccessibilityFeaturesTestValue);
    final previousMap = MapLibrePlatform.createInstance;
    MapLibrePlatform.createInstance = FakeMapPlatform.new;
    addTearDown(() => MapLibrePlatform.createInstance = previousMap);
    final env = await TestEnv.create();
    await env.prefs.setBool('onboardingDone', true);
    await env.auth.signInWithEmail('demo@arkada.app', 'demo1234');
    final here = env.backend.seed?.center ?? const GeoPoint(41.0082, 28.9784);
    late WidgetRef ref;
    await tester.pumpWidget(env.wrap(
      Consumer(builder: (context, r, _) {
        ref = r;
        return screen;
      }),
      overrides: [
        locationSourceProvider.overrideWithValue(_Here(here)),
        if (fixedTracker) locationTrackerProvider.overrideWith(() => _FixedTracker(here)),
      ],
    ));
    await _settle(tester);
    return (env, ref);
  }

  testWidgets('ekran okuyucu açık: haritada en yakın arkadaş şeridi, dokununca liste',
      (tester) async {
    final (_, ref) = await open(tester, const HomeMapScreen(), screenReader: true);
    final pill = find.byKey(const Key('pill-nearby-list'));
    expect(pill, findsOneWidget);

    // Şeritteki ad gerçekten en yakın arkadaş.
    final me = ref.read(locationTrackerProvider).point;
    expect(me, isNotNull);
    final nearest = sortByDistance(ref.read(friendViewsProvider), me).first;
    final text = tester
        .widgetList<Text>(find.descendant(of: pill, matching: find.byType(Text)))
        .map((t) => t.data)
        .join();
    expect(text, contains('Nearest: ${nearest.user!.displayName}'));
    expect(_compass.any(text.contains), isTrue, reason: text);
    expect(RegExp(r'\d+(\.\d+)?\s*(km|m)\b').hasMatch(text), isTrue, reason: text);
    // Dokunma hedefi en az 48 dp (D57).
    expect(tester.getSize(pill).height, greaterThanOrEqualTo(48 + 8));

    await tester.tap(pill);
    await _settle(tester, rounds: 10);
    await tester.pumpAndSettle();
    expect(find.byType(FriendsScreen), findsOneWidget);
  });

  testWidgets('ekran okuyucu kapalı: şerit yok (görenler için Arkadaşlar düğmesi var)',
      (tester) async {
    await open(tester, const HomeMapScreen(), screenReader: false);
    expect(find.byKey(const Key('pill-nearby-list')), findsNothing);
  });

  testWidgets('buluşma listesi: satırda uzaklık ve yön', (tester) async {
    final (_, ref) = await open(
      tester,
      const MeetupsScreen(),
      screenReader: false,
      fixedTracker: true,
    );
    final meetups = ref.read(liveMeetupsProvider);
    expect(meetups, isNotEmpty, reason: 'demo verisinde buluşma yok');
    final me = ref.read(locationTrackerProvider).point!;
    for (final m in meetups) {
      final row = tester.widget<Text>(find.byKey(Key('meetup-where-${m.id}')));
      final expected = formatDistance(haversineMeters(me, m.point), locale: 'en');
      expect(row.data, startsWith(expected), reason: row.data);
      expect(_compass.any(row.data!.contains), isTrue, reason: row.data);
    }
  });
}
