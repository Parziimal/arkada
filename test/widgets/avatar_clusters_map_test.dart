// D123: haritada üst üste binen arkadaşlar tek avatarda "+2"; dokununca
// kamera yaklaşır, aynı yerdeyseler liste açılır.
import 'dart:convert';
import 'dart:math' show Point;
import 'dart:ui' as ui;

import 'package:arkada/core/geo/geo.dart';
import 'package:arkada/core/location/location_source.dart';
import 'package:arkada/core/location/upload_policy.dart';
import 'package:arkada/data/models/app_user.dart';
import 'package:arkada/data/models/user_location.dart';
import 'package:arkada/data/repositories/location_repository.dart';
import 'package:arkada/features/friends/friend_sheet.dart';
import 'package:arkada/features/map/home_map_screen.dart';
import 'package:arkada/features/map/map_layers.dart';
import 'package:arkada/state/providers.dart';
import 'package:arkada/widgets/avatar_renderer.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:maplibre_gl/maplibre_gl.dart'
    show CameraPosition, LatLng, MapLibrePlatform;
import 'package:material_ui/material_ui.dart';

import 'fake_map_platform.dart';
import 'helpers.dart';

/// Seed arkadaşlarından ~10 km uzakta: başka kimse karışmasın.
const _spot = GeoPoint(41.05, 29.10);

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

Future<void> _settle(WidgetTester tester, [int rounds = 10]) async {
  for (var i = 0; i < rounds; i++) {
    await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 20)));
    await tester.pump(const Duration(milliseconds: 100));
  }
}

void main() {
  setUp(rootBundle.clear);

  testWidgets('"+N" görseli: sol altta koyu daire, yoksa orası boş', (tester) async {
    const user = AppUser(uid: 'u1', displayName: 'Ali Veli');
    Future<ui.Color> pixel(int more) async {
      final png = (await tester.runAsync(() => AvatarRenderer.renderInDart(user, more: more)))!;
      final image = (await tester.runAsync(() async {
        final codec = await ui.instantiateImageCodec(png);
        return (await codec.getNextFrame()).image;
      }))!;
      final bytes = (await tester.runAsync(() => image.toByteData()))!;
      // Dairenin içinde, "+2" yazısının altında (test yazı tipi dolu kutu).
      const x = 28, y = 115;
      final i = (y * image.width + x) * 4;
      return ui.Color.fromARGB(
        bytes.getUint8(i + 3),
        bytes.getUint8(i),
        bytes.getUint8(i + 1),
        bytes.getUint8(i + 2),
      );
    }

    expect(await pixel(2), AvatarRenderer.moreColor);
    expect(await pixel(0), isNot(AvatarRenderer.moreColor));
    expect(AvatarRenderer.moreText(2), '+2');
    expect(AvatarRenderer.moreText(250), '+99');
  });

  testWidgets('kümeleme: önderde "+2", ötekiler gizli; dokununca yaklaşır, '
      'aynı yerdekiler listeden seçilir, çok yaklaşınca ayrılır', (tester) async {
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
    final repo = LocationRepository(env.db);
    final now = DateTime.now();
    // Ayşe ile Mehmet 5 m, Zeynep 30 m ötede (aynı kafenin önü).
    await repo.publish(UserLocation(uid: 'u_ayse', point: _spot, updatedAt: now));
    await repo.publish(
      UserLocation(uid: 'u_mehmet', point: offsetMeters(_spot, 5, 0), updatedAt: now),
    );
    await repo.publish(
      UserLocation(uid: 'u_zeynep', point: offsetMeters(_spot, 0, 30), updatedAt: now),
    );
    await tester.pumpWidget(env.wrap(const HomeMapScreen(), overrides: [
      locationSourceProvider.overrideWithValue(_Quiet()),
    ]));
    await _settle(tester);
    map.onMapStyleLoadedPlatform(null);
    await _settle(tester);

    expect(map.layers[MapLayers.peopleLayer]?.filter, [
      '!',
      ['has', 'hide'],
    ]);
    Map<String, Map<String, dynamic>> people() => {
          for (final f in jsonDecode(map.geoJsonWrites[MapLayers.peopleSource]!.last)['features']
              as List)
            f['id'] as String: (f['properties'] as Map).cast<String, dynamic>(),
        };
    final layers = tester.state<HomeMapScreenState>(find.byType(HomeMapScreen)).debugLayers!;

    // Başlangıç zoom'u 14,5: üçü tek kümede, önder adına göre ilk olan Ayşe.
    expect(layers.debugClusters, {
      'u_ayse': ['u_ayse', 'u_mehmet', 'u_zeynep'],
    });
    var p = people();
    expect(p['u_ayse']!['more'], 2);
    expect(p['u_ayse']!['icon'], endsWith('-more2'));
    expect(p['u_ayse']!.containsKey('hide'), isFalse);
    expect(p['u_mehmet']!['hide'], isTrue);
    expect(p['u_zeynep']!['hide'], isTrue);
    expect(p['u_can']!.containsKey('hide'), isFalse, reason: 'uzaktaki arkadaş tek başına');
    expect(layers.debugImageSignatures.keys, contains(p['u_ayse']!['icon']));

    // Kümeye dokununca kişi kartı değil, kamera hepsini ayıracak kadar yaklaşır.
    map.cameraUpdates.clear();
    void tapAyse() => map.onFeatureTappedPlatform({
          'id': 'u_ayse',
          'layerId': MapLayers.peopleLayer,
          'point': const Point<double>(10, 10),
          'latLng': LatLng(_spot.lat, _spot.lng),
        });
    tapAyse();
    await _settle(tester);
    expect(find.byType(FriendSheet), findsNothing);
    expect(map.cameraUpdates, hasLength(1));
    final update = map.cameraUpdates.single! as List;
    expect(update[0], 'newLatLngZoom');
    expect(update[2] as double, inInclusiveRange(15.5, 18));

    // Kamera 17'de durdu: Zeynep ayrıldı, Ayşe ile Mehmet hâlâ tek avatar.
    map.onCameraIdlePlatform(CameraPosition(target: LatLng(_spot.lat, _spot.lng), zoom: 17));
    await _settle(tester);
    expect(layers.debugClusters, {
      'u_ayse': ['u_ayse', 'u_mehmet'],
    });
    p = people();
    expect(p['u_ayse']!['more'], 1);
    expect(p['u_zeynep']!.containsKey('hide'), isFalse);
    expect(p['u_mehmet']!['hide'], isTrue);

    // 5 m arayla en yakın düzeyde de ayrılmazlar: liste açılır.
    await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 900)));
    map.cameraUpdates.clear();
    tapAyse();
    await _settle(tester);
    expect(map.cameraUpdates, isEmpty);
    expect(find.byKey(const Key('cluster-sheet')), findsOneWidget);
    expect(find.text('2 friends here'), findsOneWidget);
    expect(find.byKey(const Key('cluster-u_ayse')), findsOneWidget);
    await tester.tap(find.byKey(const Key('cluster-u_mehmet')));
    await _settle(tester);
    expect(find.byKey(const Key('cluster-sheet')), findsNothing);
    expect(find.byType(FriendSheet), findsOneWidget);
    expect(find.text('Mehmet Kaya'), findsWidgets);
    await tester.tapAt(const Offset(20, 40)); // kartı kapat
    await _settle(tester);

    // Elle çok yaklaşınca herkes ayrı.
    map.onCameraIdlePlatform(CameraPosition(target: LatLng(_spot.lat, _spot.lng), zoom: 19.5));
    await _settle(tester);
    expect(layers.debugClusters, isEmpty);
    p = people();
    expect([for (final v in p.values) if (v.containsKey('hide')) v], isEmpty);
    expect(p['u_ayse']!.containsKey('more'), isFalse);
    expect(p['u_ayse']!['icon'], isNot(endsWith('-more1')));
  });
}
