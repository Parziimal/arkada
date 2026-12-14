// D126: hareket ederken kendi konumumda gidilen yöne bakan ok.
import 'dart:async';
import 'dart:convert';
import 'dart:ui' as ui;

import 'package:arkada/core/geo/geo.dart';
import 'package:arkada/core/location/location_source.dart';
import 'package:arkada/core/location/upload_policy.dart';
import 'package:arkada/features/map/home_map_screen.dart';
import 'package:arkada/features/map/map_layers.dart';
import 'package:arkada/state/location_tracker.dart';
import 'package:arkada/state/providers.dart';
import 'package:arkada/widgets/avatar_renderer.dart';
import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:maplibre_gl/maplibre_gl.dart' show MapLibrePlatform;

import '../state/location_tracker_test.dart' show setLifecycle;
import 'fake_map_platform.dart';
import 'helpers.dart';

class _NoLocation implements LocationSource {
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

void main() {
  setUp(rootBundle.clear);

  testWidgets('ok görseli: vurgu renginde, beyaz çerçeveli, ucu yukarıda', (tester) async {
    const pink = AvatarRenderer.defaultHighlight;
    final png = (await tester.runAsync(() => AvatarRenderer.renderHeadingArrowInDart(pink)))!;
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

    expect(image.width, AvatarRenderer.arrowSize);
    expect(at(32, 30), pink, reason: 'okun gövdesi');
    expect(at(32, 3), const ui.Color(0xFFFFFFFF), reason: 'ucun beyaz çerçevesi');
    expect(at(32, 58).a, lessThan(0.5), reason: 'kuyruktaki çentik boş');
  });

  testWidgets('yürürken ok gidilen yönde, dururken yok; arkadaşlarda hiç yok', (tester) async {
    final map = FakeMapPlatform(create: true);
    final previousMap = MapLibrePlatform.createInstance;
    MapLibrePlatform.createInstance = () => map;
    addTearDown(() => MapLibrePlatform.createInstance = previousMap);
    final env = await TestEnv.create();
    await env.auth.signInWithEmail('demo@arkada.app', 'demo1234');
    await setLifecycle(AppLifecycleState.resumed);
    Future<void> settle() async {
      for (var i = 0; i < 12; i++) {
        await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 20)));
        await tester.pump(const Duration(milliseconds: 200));
      }
    }

    late WidgetRef ref;
    await tester.pumpWidget(env.wrap(
      Consumer(builder: (context, r, _) {
        ref = r;
        return const HomeMapScreen();
      }),
      overrides: [locationSourceProvider.overrideWithValue(_NoLocation())],
    ));
    const home = GeoPoint(40.9900, 29.0300);
    Future<void> sample(GeoPoint p, {double speed = 0, double heading = 0}) async {
      unawaited(ref.read(locationTrackerProvider.notifier).injectSample(
            LocationSample(point: p, time: DateTime.now(), speedMps: speed, heading: heading),
          ));
      await settle();
    }

    await sample(home, speed: 1.4, heading: 90);
    map.onMapStyleLoadedPlatform(null);
    await settle();

    final layer = map.layers[MapLayers.headingLayer]!;
    expect(layer.source, MapLayers.peopleSource);
    expect(layer.filter, ['has', 'heading']);
    expect(layer.properties['icon-rotation-alignment'], 'map');
    Map<String, Map<String, dynamic>> people() => {
          for (final f in jsonDecode(map.geoJsonWrites[MapLayers.peopleSource]!.last)['features']
              as List)
            f['id'] as String: (f['properties'] as Map).cast<String, dynamic>(),
        };
    var p = people();
    expect(p['u_demo']!['heading'], 90);
    expect(p['u_demo']!['arrow'], startsWith('heading-arrow-'));
    final home0 = tester.state<HomeMapScreenState>(find.byType(HomeMapScreen));
    expect(home0.debugLayers!.debugImageSignatures.keys, contains(p['u_demo']!['arrow']));
    expect([for (final e in p.entries) if (e.key != 'u_demo' && e.value.containsKey('heading')) e.key],
        isEmpty, reason: 'arkadaşların yönü gösterilmez');

    // Yön değişince ok döner; -10° 350° olur.
    await sample(offsetMeters(home, 0, 20), speed: 1.4, heading: -10);
    expect(people()['u_demo']!['heading'], 350);

    // Durunca ok kalkar.
    await sample(offsetMeters(home, 0, 20), speed: 0.2, heading: 120);
    p = people();
    expect(p['u_demo']!.containsKey('heading'), isFalse);
    expect(p['u_demo']!.containsKey('arrow'), isFalse);
  });
}
