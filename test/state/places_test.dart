// D111: ev / iş / okul. Yerler yalnız telefonda; sunucuya yalnız etiket gider.
import 'dart:convert';

import 'package:arkada/core/geo/geo.dart';
import 'package:arkada/core/location/location_source.dart';
import 'package:arkada/core/location/upload_policy.dart';
import 'package:arkada/data/models/my_place.dart';
import 'package:arkada/features/friends/friend_sheet.dart';
import 'package:arkada/features/map/home_map_screen.dart';
import 'package:arkada/features/map/map_layers.dart';
import 'package:arkada/features/settings/places_screen.dart';
import 'package:arkada/state/location_tracker.dart';
import 'package:arkada/state/places.dart';
import 'package:arkada/state/providers.dart';
import 'package:arkada/state/settings_controller.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:maplibre_gl/maplibre_gl.dart' show MapLibrePlatform;
import 'package:material_ui/material_ui.dart';

import '../widgets/fake_map_platform.dart';
import '../widgets/helpers.dart';

const _home = GeoPoint(40.9876, 29.0287);

class _Quiet implements LocationSource {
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

class _AtHome extends LocationTracker {
  @override
  TrackerState build() => TrackerState(me: LocationSample(point: _home, time: DateTime.now()));
}

class _Unknown extends LocationTracker {
  @override
  TrackerState build() => const TrackerState();
}

Future<void> _settle(WidgetTester tester, [int rounds = 6]) async {
  for (var i = 0; i < rounds; i++) {
    await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 20)));
    await tester.pump(const Duration(milliseconds: 50));
  }
}

void main() {
  test('içerde / dışarda: 150 m\'de girer, 250 m\'yi geçmeden çıkmaz; en yakını seçer', () {
    final work = offsetMeters(_home, 0, 1000);
    final places = {PlaceKind.home: _home, PlaceKind.work: work};
    expect(placeAt(_home, places), PlaceKind.home);
    expect(placeAt(offsetMeters(_home, 140, 0), places), PlaceKind.home);
    expect(placeAt(offsetMeters(_home, 200, 0), places), isNull, reason: 'henüz girmedi');
    expect(placeAt(offsetMeters(_home, 200, 0), places, previous: PlaceKind.home), PlaceKind.home,
        reason: 'kapının önünde oynayan GPS çıkarmaz');
    expect(placeAt(offsetMeters(_home, 300, 0), places, previous: PlaceKind.home), isNull);
    expect(placeAt(offsetMeters(work, 0, -100), places), PlaceKind.work);
    // Silinmiş önceki yer korunmaz.
    expect(placeAt(_home, {PlaceKind.work: work}, previous: PlaceKind.home), isNull);
    // İki yer üst üsteyse en yakını.
    final school = offsetMeters(_home, 100, 0);
    expect(placeAt(offsetMeters(_home, 80, 0), {PlaceKind.home: _home, PlaceKind.school: school}),
        PlaceKind.school);
  });

  test('saklama: bozuk ya da bilinmeyen kayıt yok sayılır', () {
    final places = {PlaceKind.home: _home, PlaceKind.school: const GeoPoint(41, 29)};
    expect(decodePlaces(encodePlaces(places)), places);
    expect(decodePlaces('{"home":[1],"x":[1,2],"work":[40.5,29.5]}'),
        {PlaceKind.work: const GeoPoint(40.5, 29.5)});
    expect(decodePlaces('bozuk'), isEmpty);
    expect(decodePlaces(null), isEmpty);
  });

  testWidgets('ayarlardan "Buradayım": telefonda saklanır, sunucuya yalnız etiket gider; '
      'kaldırınca etiket hemen kalkar', (tester) async {
    final env = await TestEnv.create();
    await env.auth.signInWithEmail('demo@arkada.app', 'demo1234');
    late WidgetRef ref;
    await tester.pumpWidget(env.wrap(
      Consumer(builder: (context, r, _) {
        ref = r;
        return const PlacesScreen();
      }),
      overrides: [locationSourceProvider.overrideWithValue(_Quiet())],
    ));
    await _settle(tester);
    await tester.runAsync(() => ref
        .read(locationTrackerProvider.notifier)
        .injectSample(LocationSample(point: offsetMeters(_home, 30, 20), time: DateTime.now())));
    await _settle(tester);
    Future<Map<String, dynamic>> loc() async =>
        (await env.db.doc('locations/u_demo').get()).data()!;
    expect((await tester.runAsync(loc))!.containsKey('place'), isFalse);
    expect(find.text('Not set'), findsNWidgets(3));

    await tester.tap(find.byKey(const Key('place-set-home')));
    await _settle(tester);
    expect(find.text('Home saved'), findsOneWidget);
    expect(find.text('Saved · you are here now'), findsOneWidget);
    // Telefonda, hesaba bağlı.
    expect(decodePlaces(env.prefs.getString(MyPlaces.keyFor('u_demo')))[PlaceKind.home],
        offsetMeters(_home, 30, 20));
    // Sunucuda yalnız etiket; yerin koordinatı hiçbir belgede yok.
    final d = (await tester.runAsync(loc))!;
    expect(d['place'], 'home');
    expect(d.keys.toSet(), {'lat', 'lng', 'accuracy', 'heading', 'speed', 'updatedAt', 'expireAt', 'place'});

    await tester.tap(find.byKey(const Key('place-remove-home')));
    await _settle(tester);
    expect((await tester.runAsync(loc))!.containsKey('place'), isFalse);
    expect(env.prefs.getString(MyPlaces.keyFor('u_demo')), isNull);
  });

  testWidgets('evden çıkınca etiket kalkar; hayalet modda hiçbir şey gitmez', (tester) async {
    final env = await TestEnv.create();
    await env.auth.signInWithEmail('demo@arkada.app', 'demo1234');
    await env.prefs.setString(MyPlaces.keyFor('u_demo'), encodePlaces({PlaceKind.home: _home}));
    late WidgetRef ref;
    await tester.pumpWidget(env.wrap(
      Consumer(builder: (context, r, _) {
        ref = r;
        r.watch(currentUidProvider);
        r.watch(myPlacesProvider);
        return const SizedBox();
      }),
      overrides: [locationSourceProvider.overrideWithValue(_Quiet())],
    ));
    await _settle(tester);
    final tracker = ref.read(locationTrackerProvider.notifier);
    Future<Map<String, dynamic>?> loc() async => (await env.db.doc('locations/u_demo').get()).data();
    final t0 = DateTime.now();
    await tester.runAsync(() => tracker.injectSample(LocationSample(point: _home, time: t0)));
    await _settle(tester);
    expect((await tester.runAsync(loc))!['place'], 'home');

    await tester.runAsync(() => tracker.injectSample(LocationSample(
        point: offsetMeters(_home, 0, 600), time: t0.add(const Duration(seconds: 30)), speedMps: 1.4)));
    await _settle(tester);
    expect((await tester.runAsync(loc))!.containsKey('place'), isFalse);

    ref.read(settingsProvider.notifier).setGhostMode(true);
    await _settle(tester);
    await tester.runAsync(() => tracker.injectSample(LocationSample(
        point: _home, time: t0.add(const Duration(minutes: 2)))));
    await _settle(tester);
    expect(await tester.runAsync(loc), isNull, reason: 'hayalet modda konum da etiket de yok');
  });

  testWidgets('konum bilinmiyorsa "Buradayım" kaydetmez, nedenini söyler', (tester) async {
    final env = await TestEnv.create();
    await env.auth.signInWithEmail('demo@arkada.app', 'demo1234');
    await tester.pumpWidget(env.wrap(
      const PlacesScreen(),
      overrides: [locationTrackerProvider.overrideWith(_Unknown.new)],
    ));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('place-set-work')));
    await tester.pump();
    expect(find.textContaining('location is not known'), findsOneWidget);
    expect(env.prefs.getString(MyPlaces.keyFor('u_demo')), isNull);
  });

  testWidgets('arkadaş kartı "🏠 evde", haritada avatar rozeti 🏠', (tester) async {
    tester.view.physicalSize = const Size(1080, 2400);
    tester.view.devicePixelRatio = 2.625;
    addTearDown(tester.view.reset);
    final env = await TestEnv.create(locale: 'tr');
    await env.auth.signInWithEmail('demo@arkada.app', 'demo1234');
    // Can'ın durumu yok: rozet yalnız yerden gelir.
    await env.db.doc('locations/u_can').update({'place': 'home', 'speed': 0});
    await tester.pumpWidget(env.wrap(
      const Scaffold(body: FriendSheet(uid: 'u_can')),
      locale: 'tr',
      overrides: [locationTrackerProvider.overrideWith(_AtHome.new)],
    ));
    await _settle(tester);
    final where = tester.widget<Text>(find.byKey(const Key('friend-sheet-where'))).data!;
    expect(where, startsWith('🏠 evde · '));

    // Önceki ProviderScope kapansın (farklı override'larla yeniden kurulur).
    await tester.pumpWidget(const SizedBox());
    final map = FakeMapPlatform(create: true);
    final previous = MapLibrePlatform.createInstance;
    MapLibrePlatform.createInstance = () => map;
    addTearDown(() => MapLibrePlatform.createInstance = previous);
    await env.prefs.setBool('onboardingDone', true);
    await tester.pumpWidget(env.wrap(const HomeMapScreen(), locale: 'tr', overrides: [
      locationSourceProvider.overrideWithValue(_Quiet()),
    ]));
    await _settle(tester, 10);
    map.onMapStyleLoadedPlatform(null);
    await _settle(tester, 10);
    final state = tester.state<HomeMapScreenState>(find.byType(HomeMapScreen));
    final sig = state.debugLayers!.debugImageSignatures.entries
        .firstWhere((e) => e.key.startsWith('avatar-u_can-'))
        .value;
    expect(sig.split('|')[6], '🏠');
    final people = jsonDecode(map.geoJsonWrites[MapLayers.peopleSource]!.last)['features'] as List;
    expect(jsonEncode(people), isNot(contains('home')), reason: 'harita verisinde yer adı yok');
  });
}
