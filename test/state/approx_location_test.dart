// D110: kişi bazında "yalnız semt" (~1 km) konum paylaşımı.
import 'dart:convert';
import 'dart:math' as math;

import 'package:arkada/core/geo/approx_grid.dart';
import 'package:arkada/core/geo/geo.dart';
import 'package:arkada/core/location/approx_sharing.dart';
import 'package:arkada/core/location/location_source.dart';
import 'package:arkada/core/location/upload_policy.dart';
import 'package:arkada/features/friends/friend_sheet.dart';
import 'package:arkada/features/map/home_map_screen.dart';
import 'package:arkada/features/map/map_layers.dart';
import 'package:arkada/features/settings/visibility_screen.dart';
import 'package:arkada/state/location_tracker.dart';
import 'package:arkada/state/providers.dart';
import 'package:arkada/state/settings_controller.dart';
import 'package:cloud_firestore/cloud_firestore.dart' show Timestamp;
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:maplibre_gl/maplibre_gl.dart' show MapLibrePlatform;
import 'package:material_ui/material_ui.dart';

import '../widgets/fake_map_platform.dart';
import '../widgets/helpers.dart';

const _here = GeoPoint(40.9876, 29.0287);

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

class _FixedTracker extends LocationTracker {
  @override
  TrackerState build() => TrackerState(me: LocationSample(point: _here, time: DateTime.now()));
}

Future<void> _settle(WidgetTester tester, [int rounds = 6]) async {
  for (var i = 0; i < rounds; i++) {
    await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 20)));
    await tester.pump(const Duration(milliseconds: 50));
  }
}

void main() {
  group('ızgara', () {
    test('hücre ~1,1 km kare, merkez tam konumdan farklı ve geçerli', () {
      for (final p in [
        _here,
        const GeoPoint(-33.8688, 151.2093),
        const GeoPoint(64.1466, -21.9426),
        const GeoPoint(0.0001, -0.0001),
        const GeoPoint(89.999, 179.999),
        const GeoPoint(-89.999, -179.999),
      ]) {
        final c = ApproxGrid.cellCenter(p);
        expect(c.lat, inInclusiveRange(-90, 90));
        expect(c.lng, inInclusiveRange(-180, 180));
        expect(ApproxGrid.contains(c, p), isTrue, reason: '$p kendi hücresinde');
        expect(ApproxGrid.cellCenter(c), c, reason: 'merkez yine kendi hücresinde');
      }
      final c = ApproxGrid.cellCenter(_here);
      expect(c, isNot(_here));
      expect(haversineMeters(c, _here), lessThan(800));
      // Kenarlar: kuzey-güney ve doğu-batı ~1,1 km.
      final ns = haversineMeters(GeoPoint(c.lat - 0.005, c.lng), GeoPoint(c.lat + 0.005, c.lng));
      final step = 0.01 / _cosDeg(c.lat);
      final ew = haversineMeters(GeoPoint(c.lat, c.lng - step / 2), GeoPoint(c.lat, c.lng + step / 2));
      expect(ns, closeTo(1112, 5));
      expect(ew, closeTo(1112, 5));
      // Aynı hücredeki iki nokta aynı merkezi verir: hücre içindeki hareket görünmez.
      final inside = offsetMeters(c, 300, -300);
      expect(ApproxGrid.cellCenter(inside), c);
    });

    test('sınırda oynayan konum hücreyi titretmez; uzaklaşınca değişir', () {
      final c = ApproxGrid.cellCenter(_here);
      final northEdge = GeoPoint(c.lat + 0.005, c.lng);
      // Sınırın 100 m ötesi: hâlâ eski hücre (pay 250 m).
      final justOut = offsetMeters(northEdge, 0, 100);
      expect(ApproxGrid.cellCenter(justOut), isNot(c), reason: 'kendi başına yan hücrede');
      expect(ApproxGrid.next(justOut, c), c);
      // Geri dönüp yeniden çıkmak da değiştirmez.
      expect(ApproxGrid.next(offsetMeters(northEdge, 0, -50), c), c);
      // 400 m ötesi: yeni hücre.
      final out = offsetMeters(northEdge, 0, 400);
      expect(ApproxGrid.next(out, c), ApproxGrid.cellCenter(out));
      // İlk konumda doğrudan hücresi.
      expect(ApproxGrid.next(_here, null), c);
    });

    test('haritadaki daire: zoom 15\'te ~800 m', () {
      final r0 = MapLayers.approxRadiusAtZoom0(_here.lat);
      final metersPerPixelZ15 = 40075016.686 / 512 / 32768 * _cosDeg(_here.lat);
      expect(r0 * 32768 * metersPerPixelZ15, closeTo(ApproxGrid.displayRadiusM, 0.01));
    });
  });

  group('yazma kararı', () {
    final writes = <(GeoPoint, DateTime)>[];
    var clears = 0;
    late ApproxSharing a;
    setUp(() {
      writes.clear();
      clears = 0;
      a = ApproxSharing(
        publish: (c, at) async => writes.add((c, at)),
        clear: () async => clears++,
      );
    });
    LocationSample at(GeoPoint p, int minutes) =>
        LocationSample(point: p, time: DateTime(2026, 12, 14, 12).add(Duration(minutes: minutes)));

    test('kapalıyken hiç yazmaz; açılınca son konumla hemen yazar', () async {
      await a.onPublish(at(_here, 0));
      expect(writes, isEmpty);
      await a.setEnabled(true, last: at(_here, 0));
      expect(writes.single.$1, ApproxGrid.cellCenter(_here));
    });

    test('aynı hücrede 9 dk dolmadan yazmaz; hücre değişince ya da 9 dk sonra yazar', () async {
      await a.setEnabled(true);
      await a.onPublish(at(_here, 0));
      await a.onPublish(at(offsetMeters(_here, 30, 30), 1));
      await a.onPublish(at(offsetMeters(_here, 60, 0), 5));
      expect(writes, hasLength(1));
      await a.onPublish(at(_here, 9));
      expect(writes, hasLength(2), reason: 'tazeleme: "x dk önce" eskimesin');
      final far = offsetMeters(_here, 0, 3000);
      await a.onPublish(at(far, 10));
      expect(writes, hasLength(3));
      expect(writes.last.$1, ApproxGrid.cellCenter(far));
      for (final (c, _) in writes) {
        expect(c == _here || c == far, isFalse, reason: 'tam konum yazılmaz');
      }
    });

    test('kapanınca belge silinir; yeniden açılınca hücre baştan hesaplanır', () async {
      await a.setEnabled(true, last: at(_here, 0));
      await a.setEnabled(false);
      expect(clears, 1);
      expect(a.cell, isNull);
      await a.onPublish(at(_here, 1));
      expect(writes, hasLength(1), reason: 'kapalıyken yazmaz');
      await a.setEnabled(true, last: at(_here, 2));
      expect(writes, hasLength(2));
    });
  });

  testWidgets('paylaşan taraf: yalnız semt seçilince yuvarlanmış belge yazılır, '
      'hayalet modda ikisi de silinir, seçim kalkınca semt belgesi silinir', (tester) async {
    final env = await TestEnv.create();
    await env.auth.signInWithEmail('demo@arkada.app', 'demo1234');
    late WidgetRef ref;
    await tester.pumpWidget(env.wrap(
      Consumer(builder: (context, r, _) {
        ref = r;
        r.watch(friendsProvider);
        return const SizedBox();
      }),
      overrides: [locationSourceProvider.overrideWithValue(_Quiet())],
    ));
    final tracker = ref.read(locationTrackerProvider.notifier);
    await _settle(tester);
    Future<Map<String, dynamic>?> approxDoc() async =>
        (await env.db.doc('approxLocations/u_demo').get()).data();
    Future<bool> exactExists() async => (await env.db.doc('locations/u_demo').get()).exists;

    await tester.runAsync(() => tracker.injectSample(LocationSample(point: _here, time: DateTime.now())));
    await _settle(tester);
    expect(await tester.runAsync(exactExists), isTrue);
    expect(await tester.runAsync(approxDoc), isNull, reason: 'yalnız semt gören yokken yazılmaz');

    await tester.runAsync(() => ref.read(friendRepoProvider).setApprox('u_demo', 'u_ayse', true));
    await _settle(tester);
    final d = (await tester.runAsync(approxDoc))!;
    final cell = ApproxGrid.cellCenter(_here);
    expect((d['lat'], d['lng']), (cell.lat, cell.lng));
    expect(d.keys.toSet(), {'lat', 'lng', 'updatedAt', 'expireAt'});
    expect(d['updatedAt'], isA<Timestamp>());

    // Hücre içinde yürümek belgeyi değiştirmez.
    await tester.runAsync(() => tracker.injectSample(LocationSample(
        point: offsetMeters(_here, 40, 40), time: DateTime.now().add(const Duration(seconds: 20)), speedMps: 1.4)));
    await _settle(tester);
    expect((await tester.runAsync(approxDoc))!['updatedAt'], d['updatedAt']);

    // Hayalet mod: tam ve yaklaşık konum silinir; çıkınca ikisi de geri gelir.
    ref.read(settingsProvider.notifier).setGhostMode(true);
    await _settle(tester);
    expect(await tester.runAsync(exactExists), isFalse);
    expect(await tester.runAsync(approxDoc), isNull);
    ref.read(settingsProvider.notifier).setGhostMode(false);
    await _settle(tester);
    expect(await tester.runAsync(exactExists), isTrue);
    expect((await tester.runAsync(approxDoc))?['lat'], cell.lat);

    await tester.runAsync(() => ref.read(friendRepoProvider).setApprox('u_demo', 'u_ayse', false));
    await _settle(tester);
    expect(await tester.runAsync(approxDoc), isNull, reason: 'son "yalnız semt" kalktı');
    expect(await tester.runAsync(exactExists), isTrue);
  });

  Future<TestEnv> approxFriend() async {
    final env = await TestEnv.create(locale: 'tr');
    await env.auth.signInWithEmail('demo@arkada.app', 'demo1234');
    await env.db.doc('users/u_ayse/friends/u_demo').update({'approx': true});
    await env.db.doc('approxLocations/u_ayse').set({
      'lat': 41.005,
      'lng': 29.006,
      'updatedAt': Timestamp.now(),
    });
    return env;
  }

  testWidgets('gören taraf: yalnız semt açan arkadaşın tam konumu değil hücresi okunur', (tester) async {
    final env = await approxFriend();
    late WidgetRef ref;
    await tester.pumpWidget(env.wrap(Consumer(builder: (context, r, _) {
      ref = r;
      r.watch(friendLocationProvider('u_ayse'));
      return const SizedBox();
    })));
    await _settle(tester);
    final loc = ref.read(friendLocationProvider('u_ayse')).value!;
    expect(loc.approximate, isTrue);
    expect(loc.point, const GeoPoint(41.005, 29.006));
    expect(loc.speedMps, 0);
    expect(loc.accuracyM, ApproxGrid.displayRadiusM);
    expect(ref.read(friendShareModeProvider('u_ayse')).value, ShareMode.approx);

    // Arkadaş seçimi geri alınca yine tam konum.
    await tester.runAsync(() => env.db.doc('users/u_ayse/friends/u_demo').update({'approx': false}));
    await _settle(tester);
    final exact = ref.read(friendLocationProvider('u_ayse')).value!;
    expect(exact.approximate, isFalse);
    expect(exact.point, isNot(const GeoPoint(41.005, 29.006)));
  });

  testWidgets('kişi kartı "yaklaşık konum" der', (tester) async {
    final env = await approxFriend();
    await tester.pumpWidget(env.wrap(
      const Scaffold(body: FriendSheet(uid: 'u_ayse')),
      locale: 'tr',
      overrides: [locationTrackerProvider.overrideWith(_FixedTracker.new)],
    ));
    await _settle(tester);
    final where = tester.widget<Text>(find.byKey(const Key('friend-sheet-where'))).data!;
    expect(where, startsWith('📍 yaklaşık konum, ~1 km · '));
  });

  testWidgets('haritada avatarın altında yarı saydam alan dairesi', (tester) async {
    tester.view.physicalSize = const Size(1080, 2400);
    tester.view.devicePixelRatio = 2.625;
    addTearDown(tester.view.reset);
    final map = FakeMapPlatform(create: true);
    final previous = MapLibrePlatform.createInstance;
    MapLibrePlatform.createInstance = () => map;
    addTearDown(() => MapLibrePlatform.createInstance = previous);
    final env = await approxFriend();
    await env.prefs.setBool('onboardingDone', true);
    await tester.pumpWidget(env.wrap(const HomeMapScreen(), overrides: [
      locationSourceProvider.overrideWithValue(_Quiet()),
    ]));
    await _settle(tester, 10);
    map.onMapStyleLoadedPlatform(null);
    await _settle(tester, 10);

    final layer = map.layers[MapLayers.approxLayer]!;
    expect(layer.source, MapLayers.peopleSource);
    expect(layer.filter, ['==', ['get', 'approx'], true]);
    expect(layer.properties['circle-pitch-alignment'], 'map');
    final order = map.layers.keys.toList();
    expect(order.indexOf(MapLayers.approxLayer), lessThan(order.indexOf(MapLayers.peopleLayer)),
        reason: 'daire avatarın altında');

    final features = (jsonDecode(map.geoJsonWrites[MapLayers.peopleSource]!.last)['features'] as List)
        .cast<Map<String, dynamic>>();
    final ayse = features.firstWhere((f) => f['id'] == 'u_ayse');
    expect(ayse['properties']['approx'], isTrue);
    expect(ayse['properties']['r0'], closeTo(MapLayers.approxRadiusAtZoom0(41.005), 1e-9));
    expect(ayse['properties']['area'], matches(RegExp(r'^#[0-9A-F]{6}$')));
    expect(ayse['geometry']['coordinates'], [29.006, 41.005]);
    // Tam konum paylaşan arkadaşta daire yok.
    final can = features.firstWhere((f) => f['id'] == 'u_can');
    expect(can['properties'].containsKey('approx'), isFalse);
  });

  testWidgets('"Konumumu kimler görüyor": kişi başına yalnız semt seçimi', (tester) async {
    final env = await TestEnv.create();
    await env.auth.signInWithEmail('demo@arkada.app', 'demo1234');
    await tester.pumpWidget(env.wrap(const VisibilityScreen()));
    await tester.pumpAndSettle();
    final box = find.byKey(const Key('approx-u_ayse'));
    expect(box, findsOneWidget);
    await tester.tap(box);
    await tester.pumpAndSettle();
    expect((await env.db.doc('users/u_demo/friends/u_ayse').get()).data()!['approx'], isTrue);
    expect(find.textContaining('Sees only your area'), findsOneWidget);
    // Paylaşım kapatılınca seçenek gizlenir (kapalı kişiye semt de gitmez).
    await tester.tap(find.byKey(const Key('share-u_ayse')));
    await tester.pumpAndSettle();
    expect(box, findsNothing);
  });
}

double _cosDeg(double deg) => math.cos(deg * math.pi / 180);
