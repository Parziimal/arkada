// D121: arama sonuçlarının hepsi haritada, küçük iğnelerle.
import 'dart:convert';
import 'dart:math' show Point;
import 'dart:ui' as ui;

import 'package:arkada/core/geo/geo.dart';
import 'package:arkada/core/location/location_source.dart';
import 'package:arkada/core/location/upload_policy.dart';
import 'package:arkada/core/places/place.dart';
import 'package:arkada/features/map/home_map_screen.dart';
import 'package:arkada/features/map/map_layers.dart';
import 'package:arkada/features/places/place_search_screen.dart';
import 'package:arkada/state/providers.dart';
import 'package:arkada/widgets/avatar_renderer.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:maplibre_gl/maplibre_gl.dart' show LatLng, MapLibrePlatform;
import 'package:material_ui/material_ui.dart';

import 'fake_map_platform.dart';
import 'helpers.dart';

const _near = GeoPoint(40.9876, 29.0287);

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

class _Host extends StatefulWidget {
  const _Host();
  @override
  State<_Host> createState() => _HostState();
}

class _HostState extends State<_Host> {
  Object? result;
  @override
  Widget build(BuildContext context) => Scaffold(
        body: TextButton(
          key: const Key('host-open'),
          onPressed: () async {
            final r = await Navigator.of(context).push<Object>(MaterialPageRoute(
              builder: (_) => const PlaceSearchScreen(near: _near),
            ));
            setState(() => result = r);
          },
          child: const Text('open'),
        ),
      );
}

Future<void> _settle(WidgetTester tester, [int rounds = 10]) async {
  for (var i = 0; i < rounds; i++) {
    await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 20)));
    await tester.pump(const Duration(milliseconds: 100));
  }
}

void main() {
  setUp(rootBundle.clear);

  testWidgets('yer iğnesi: koyu mor çerçeveli lavanta kare (buluşmanın pembe damlası değil)',
      (tester) async {
    final png = (await tester.runAsync(() => AvatarRenderer.renderPlacePinInDart('☕')))!;
    final image = (await tester.runAsync(() async {
      final codec = await ui.instantiateImageCodec(png);
      return (await codec.getNextFrame()).image;
    }))!;
    final bytes = (await tester.runAsync(() => image.toByteData()))!;
    ui.Color at(int x, int y) {
      final i = (y * image.width + x) * 4;
      return ui.Color.fromARGB(
        bytes.getUint8(i + 3),
        bytes.getUint8(i),
        bytes.getUint8(i + 1),
        bytes.getUint8(i + 2),
      );
    }

    // Karenin içi (simgenin solu), sol kenarı ve köşenin dışı.
    expect(at(40, 50), AvatarRenderer.placePinBody);
    expect(at(26, 50), AvatarRenderer.placePinOutline, reason: 'çerçeve gövdenin dışında 3 px');
    expect(at(64, 6).a, lessThan(0.5), reason: 'karenin üstü boş');
    // Damlanın gövdesinin olduğu yerde pembe yok.
    expect(at(40, 50), isNot(AvatarRenderer.meetupPinBody));
  });

  testWidgets('arama: "hepsini haritada göster" sonuçları kategorisiyle döner', (tester) async {
    final env = await TestEnv.create();
    await tester.pumpWidget(env.wrap(const _Host()));
    await tester.tap(find.byKey(const Key('host-open')));
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('places-on-map')), findsNothing, reason: 'sonuç yokken');

    await tester.tap(find.byKey(const Key('category-cafe')));
    await tester.pumpAndSettle();
    final count = tester.widgetList(find.byWidgetPredicate(
        (w) => w.key is ValueKey<String> && (w.key! as ValueKey<String>).value.startsWith('place-result-'))).length;
    expect(count, greaterThanOrEqualTo(2));
    expect(find.text('Show all $count on the map'), findsOneWidget);
    await tester.tap(find.byKey(const Key('places-on-map')));
    await tester.pumpAndSettle();
    final result = tester.state<_HostState>(find.byType(_Host)).result;
    expect(result, isA<PlaceResults>());
    result as PlaceResults;
    expect(result.places, hasLength(count));
    expect(result.category, PlaceCategory.cafe);
  });

  testWidgets('harita: küçük iğneler, kamera hepsine, şerit; iğneye dokununca kart, '
      'şeride dokununca temizlenir', (tester) async {
    tester.view.physicalSize = const Size(1080, 2400);
    tester.view.devicePixelRatio = 2.625;
    addTearDown(tester.view.reset);
    final map = FakeMapPlatform(create: true);
    final previous = MapLibrePlatform.createInstance;
    MapLibrePlatform.createInstance = () => map;
    addTearDown(() => MapLibrePlatform.createInstance = previous);
    final env = await TestEnv.create();
    await env.prefs.setBool('onboardingDone', true);
    await env.auth.signInWithEmail('demo@arkada.app', 'demo1234');
    await tester.pumpWidget(env.wrap(const HomeMapScreen(), overrides: [
      locationSourceProvider.overrideWithValue(_Quiet()),
    ]));
    await _settle(tester);
    map.onMapStyleLoadedPlatform(null);
    await _settle(tester);
    expect(map.layers[MapLayers.placesLayer]?.source, MapLayers.placesSource);

    final places = [
      Place(name: 'Kafe A', point: offsetMeters(_near, 100, 50), category: 'cafe'),
      Place(name: 'Kafe B', point: offsetMeters(_near, -300, 200), category: 'cafe'),
      Place(name: 'Kafe C', point: offsetMeters(_near, 50, -400), category: 'cafe'),
    ];
    final state = tester.state<HomeMapScreenState>(find.byType(HomeMapScreen));
    map.cameraCalls.clear();
    // Yer iğnesi görseli gerçek zamanda çizilir (D125): sahte zamanda doğrudan
    // beklenmez, önce zaman tanınır.
    final shown = state.showPlaces(PlaceResults(places, category: PlaceCategory.cafe));
    await _settle(tester);
    await shown;
    List<dynamic> features() =>
        jsonDecode(map.geoJsonWrites[MapLayers.placesSource]!.last)['features'] as List;
    expect([for (final f in features()) f['properties']['title']], ['Kafe A', 'Kafe B', 'Kafe C']);
    expect([for (final f in features()) f['properties']['placeIndex']], [0, 1, 2]);
    // Kare yer iğnesi, kategori simgesiyle (D125); buluşmanın damlası değil.
    expect({for (final f in features()) f['properties']['icon']}, {MapLayers.placePinImage('☕')});
    expect(MapLayers.placePinImage('☕'), isNot(MapLayers.meetupPinImage));
    expect(map.cameraCalls, isNotEmpty, reason: 'kamera hepsini içine alır');
    expect(find.text('☕ 3 places on the map · Clear'), findsOneWidget);

    // Bir iğneye dokununca o yerin kartı.
    map.onFeatureTappedPlatform({
      'id': '1',
      'layerId': MapLayers.placesLayer,
      'point': const Point<double>(10, 10),
      'latLng': const LatLng(40.99, 29.02),
    });
    await _settle(tester);
    expect(find.byKey(const Key('place-sheet-title')), findsOneWidget);
    expect(find.text('Kafe B'), findsOneWidget);
    await tester.tapAt(const Offset(20, 40)); // kartı kapat
    await _settle(tester);
    expect(find.byKey(const Key('place-sheet-title')), findsNothing);
    expect(features(), hasLength(3), reason: 'kart kapanınca iğneler kalır');

    // Stil yeniden yüklenince (tema) iğneler geri gelir.
    map.onMapStyleLoadedPlatform(null);
    await _settle(tester);
    expect(features(), hasLength(3));

    await tester.tap(find.byKey(const Key('pill-places')));
    await _settle(tester);
    expect(features(), isEmpty);
    expect(find.byKey(const Key('pill-places')), findsNothing);
  });
}
