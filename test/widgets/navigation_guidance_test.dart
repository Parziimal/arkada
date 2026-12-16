// D147: yol tarifi önce önizleme ("Başlat"), sonra canlı yönlendirme.
// "Bitir" önizlemeye döner ve rota ekranda kalır; geri tuşu da önce
// yönlendirmeyi bitirir. Yürürken tahmini adım gösterilir.
import 'package:arkada/core/geo/geo.dart';
import 'package:arkada/core/location/upload_policy.dart';
import 'package:arkada/core/places/place.dart';
import 'package:arkada/core/routing/route_service.dart';
import 'package:arkada/features/navigation/navigation_screen.dart';
import 'package:arkada/state/location_tracker.dart';
import 'package:arkada/state/providers.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:maplibre_gl/maplibre_gl.dart' show MapLibrePlatform;
import 'package:material_ui/material_ui.dart';

import 'fake_map_platform.dart';
import 'helpers.dart';

const _start = GeoPoint(40.9876, 29.0287);
final _corner = offsetMeters(_start, 0, 350);
final _end = offsetMeters(_start, 200, 350);

class _Route implements RouteService {
  @override
  String get name => 'fake';
  @override
  Future<RouteResult> route(GeoPoint from, GeoPoint to, TravelMode mode) async => RouteResult(
        points: [_start, _corner, _end],
        distanceM: 550,
        durationS: 400,
        provider: 'fake',
        steps: [
          const RouteStep(instruction: 'Head north', distanceM: 350, location: _start),
          RouteStep(
            instruction: 'Turn right onto Moda Caddesi',
            distanceM: 200,
            location: _corner,
            maneuver: Maneuver.right,
          ),
          RouteStep(instruction: 'Arrive', distanceM: 0, location: _end),
        ],
      );
}

class _Movable extends LocationTracker {
  @override
  TrackerState build() => TrackerState(me: LocationSample(point: _start, time: DateTime.now()));

  void moveTo(GeoPoint p) => state = state.copyWith(me: LocationSample(point: p, time: DateTime.now()));
}

Future<void> _settle(WidgetTester tester) async {
  for (var i = 0; i < 12; i++) {
    await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 20)));
    await tester.pump(const Duration(milliseconds: 100));
  }
}

Future<void> _open(WidgetTester tester, {String locale = 'en'}) async {
  tester.view.physicalSize = const Size(1080, 2400);
  tester.view.devicePixelRatio = 2.625;
  addTearDown(tester.view.reset);
  final previousMap = MapLibrePlatform.createInstance;
  MapLibrePlatform.createInstance = FakeMapPlatform.new;
  addTearDown(() => MapLibrePlatform.createInstance = previousMap);
  final env = await TestEnv.create(locale: locale);
  await env.prefs.setBool('onboardingDone', true);
  await env.auth.signInWithEmail('demo@arkada.app', 'demo1234');
  await tester.pumpWidget(env.wrap(
    NavigationScreen.place(place: Place(name: 'Kafe', point: _end, category: 'cafe')),
    locale: locale,
    overrides: [
      locationTrackerProvider.overrideWith(_Movable.new),
      routeServiceProvider.overrideWithValue(_Route()),
    ],
  ));
  await _settle(tester);
}

NavigationScreenState _nav(WidgetTester tester) =>
    tester.state<NavigationScreenState>(find.byType(NavigationScreen));

_Movable _tracker(WidgetTester tester) => ProviderScope.containerOf(
      tester.element(find.byType(NavigationScreen)),
    ).read(locationTrackerProvider.notifier) as _Movable;

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  testWidgets('önizlemede Başlat; başlayınca bant + hızlı GPS; Bitir önizlemeye '
      'döner ve rota kalır', (tester) async {
    await _open(tester);
    expect(find.byKey(const Key('nav-start')), findsOneWidget);
    expect(find.byKey(const Key('nav-banner')), findsNothing);
    expect(find.text('Remaining'), findsOneWidget, reason: 'önizleme bilgileri');

    await tester.tap(find.byKey(const Key('nav-start')));
    await _settle(tester);
    expect(_nav(tester).debugActive, isTrue);
    expect(_tracker(tester).debugNavigating, isTrue, reason: 'saniyede bir konum');
    expect(find.byKey(const Key('nav-banner')), findsOneWidget);
    final icon = tester.widget<Icon>(find.byKey(const Key('nav-banner-icon')));
    expect(icon.icon, Icons.turn_right);
    expect(find.text('350 m'), findsOneWidget);
    expect(find.text('Turn right onto Moda Caddesi'), findsOneWidget);
    expect(find.byKey(const Key('nav-start')), findsNothing);

    // Yürüdükçe bant güncellenir.
    _tracker(tester).moveTo(offsetMeters(_start, 0, 100));
    await _settle(tester);
    expect(find.text('250 m'), findsOneWidget);

    await tester.tap(find.byKey(const Key('nav-end')));
    await _settle(tester);
    expect(_nav(tester).debugActive, isFalse);
    expect(_tracker(tester).debugNavigating, isFalse);
    expect(find.byType(NavigationScreen), findsOneWidget, reason: 'ekran kapanmaz');
    expect(find.byKey(const Key('nav-start')), findsOneWidget);
    expect(_nav(tester).debugSnapshot.route, isNotNull, reason: 'rota kaybolmaz');
  });

  testWidgets('yürürken tahmini adım; geri tuşu önce yönlendirmeyi bitirir', (tester) async {
    await _open(tester, locale: 'tr');
    await tester.tap(find.text('Yürüyerek'));
    await _settle(tester);
    // 550 m / 0,75 ≈ 733 adım kaldı.
    expect(find.text('≈ 733 adım'), findsOneWidget);

    await tester.tap(find.byKey(const Key('nav-start')));
    await _settle(tester);
    _tracker(tester).moveTo(offsetMeters(_start, 0, 60));
    await _settle(tester);
    _tracker(tester).moveTo(offsetMeters(_start, 0, 120));
    await _settle(tester);
    expect(_nav(tester).debugWalkedM, closeTo(120, 2));
    expect(find.text('👣 ≈ 160 adım yürüdün'), findsOneWidget);

    // Sistem geri tuşu: ekran kapanmaz, önizlemeye dönülür.
    await tester.binding.handlePopRoute();
    await _settle(tester);
    expect(find.byType(NavigationScreen), findsOneWidget);
    expect(_nav(tester).debugActive, isFalse);
    expect(find.byKey(const Key('nav-start')), findsOneWidget);
  });

  test('rota üzerinde ileri nokta ve adım biçimi', () {
    final line = [_start, _corner, _end];
    expect(haversineMeters(pointAlongPolyline(line, 0), _start), lessThan(0.5));
    expect(haversineMeters(pointAlongPolyline(line, 175), offsetMeters(_start, 0, 175)),
        lessThan(1));
    expect(haversineMeters(pointAlongPolyline(line, 450), offsetMeters(_corner, 100, 0)),
        lessThan(1.5));
    expect(pointAlongPolyline(line, 5000), _end);
    expect(formatSteps(1500, 'tr'), '2.000');
    expect(formatSteps(1500, 'en'), '2,000');
  });
}
