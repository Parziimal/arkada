// D133: sahte konum uygulamasından gelen konum. Belgeye yalnız o zaman
// `mock: true` yazılır; arkadaşın kartında "konum doğrulanamadı".
import 'package:arkada/core/geo/geo.dart';
import 'package:arkada/core/location/location_source.dart';
import 'package:arkada/core/location/upload_policy.dart';
import 'package:arkada/data/models/user_location.dart';
import 'package:arkada/features/friends/friend_sheet.dart';
import 'package:arkada/state/location_tracker.dart';
import 'package:arkada/state/providers.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import '../widgets/helpers.dart';

const _me = GeoPoint(40.9876, 29.0287);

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

class _AtMe extends LocationTracker {
  @override
  TrackerState build() => TrackerState(me: LocationSample(point: _me, time: DateTime.now()));
}

Future<void> _settle(WidgetTester tester, [int rounds = 6]) async {
  for (var i = 0; i < rounds; i++) {
    await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 20)));
    await tester.pump(const Duration(milliseconds: 50));
  }
}

void main() {
  test('belgeye yalnız sahteyse yazılır, okunur', () {
    final at = DateTime(2026, 12, 14, 9);
    final real = UserLocation(uid: 'u', point: _me, updatedAt: at);
    expect(real.toMap().containsKey('mock'), isFalse);
    final fake = UserLocation(uid: 'u', point: _me, updatedAt: at, mocked: true);
    expect(fake.toMap()['mock'], isTrue);
    expect(UserLocation.fromMap('u', fake.toMap()).mocked, isTrue);
    expect(UserLocation.fromMap('u', real.toMap()).mocked, isFalse);
    expect(UserLocation.fromMap('u', {...real.toMap(), 'mock': 'evet'}).mocked, isFalse);
  });

  testWidgets('sahte konum yüklenince işaretlenir, gerçeğe dönünce kalkar', (tester) async {
    final env = await TestEnv.create();
    await env.auth.signInWithEmail('demo@arkada.app', 'demo1234');
    late WidgetRef ref;
    await tester.pumpWidget(env.wrap(
      Consumer(builder: (context, r, _) {
        ref = r;
        r.watch(currentUidProvider);
        return const SizedBox();
      }),
      overrides: [locationSourceProvider.overrideWithValue(_Quiet())],
    ));
    await _settle(tester);
    Future<Map<String, dynamic>> loc() async =>
        (await env.db.doc('locations/u_demo').get()).data()!;

    await tester.runAsync(() => ref
        .read(locationTrackerProvider.notifier)
        .injectSample(LocationSample(point: _me, time: DateTime.now(), mocked: true)));
    await _settle(tester);
    expect((await tester.runAsync(loc))!['mock'], isTrue);

    await tester.runAsync(() => ref.read(locationTrackerProvider.notifier).injectSample(
        LocationSample(point: const GeoPoint(40.99, 29.03), time: DateTime.now())));
    await _settle(tester);
    expect((await tester.runAsync(loc))!.containsKey('mock'), isFalse);
  });

  testWidgets('arkadaşın kartında "konum doğrulanamadı"; gerçek konumda yok', (tester) async {
    tester.view.physicalSize = const Size(1080, 2400);
    tester.view.devicePixelRatio = 2.625;
    addTearDown(tester.view.reset);
    final env = await TestEnv.create();
    await env.auth.signInWithEmail('demo@arkada.app', 'demo1234');
    await tester.pumpWidget(env.wrap(
      const Scaffold(body: FriendSheet(uid: 'u_ayse')),
      overrides: [locationTrackerProvider.overrideWith(_AtMe.new)],
    ));
    await _settle(tester);
    expect(find.byKey(const Key('friend-mock')), findsNothing);

    await env.db.doc('locations/u_ayse').update({'mock': true});
    await _settle(tester);
    expect(find.byKey(const Key('friend-mock')), findsOneWidget);
    expect(find.text('⚠️ Location not verified: a mock location app may be on'), findsOneWidget);
  });
}
