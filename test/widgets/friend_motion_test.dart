// D96: arkadaş kartında "1,2 km kuzeydoğuda · 🚶 yürüyor".
import 'package:arkada/core/geo/geo.dart';
import 'package:arkada/core/location/motion.dart';
import 'package:arkada/core/location/upload_policy.dart';
import 'package:arkada/data/models/user_location.dart';
import 'package:arkada/features/friends/friend_sheet.dart';
import 'package:arkada/state/location_tracker.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';

import 'helpers.dart';

const _me = GeoPoint(40.9876, 29.0287);

class _FixedTracker extends LocationTracker {
  @override
  TrackerState build() => TrackerState(me: LocationSample(point: _me, time: DateTime.now()));
}

UserLocation _loc(double speed, {Duration age = Duration.zero}) => UserLocation(
      uid: 'x',
      point: _me,
      updatedAt: DateTime(2026, 12, 12, 12).subtract(age),
      speedMps: speed,
    );

void main() {
  final now = DateTime(2026, 12, 12, 12);

  test('hız ve tazelik: yürüyor / araçta / yok', () {
    expect(motionOf(_loc(0), now), isNull);
    expect(motionOf(_loc(0.5), now), isNull, reason: 'GPS oynaması yürümek değil');
    expect(motionOf(_loc(1.4), now), Motion.walking);
    expect(motionOf(_loc(UploadPolicy.drivingSpeedMps), now), Motion.driving);
    expect(motionOf(_loc(14), now), Motion.driving);
    expect(motionOf(_loc(1.4, age: const Duration(minutes: 1)), now), Motion.walking);
    // Duran kişi bir süre yüklemez; eski kayıt "yürüyor" demesin.
    expect(motionOf(_loc(1.4, age: const Duration(minutes: 3)), now), isNull);
    expect(motionOf(_loc(14, age: const Duration(minutes: 10)), now), isNull);
  });

  Future<void> show(WidgetTester tester, double speed, {Duration age = Duration.zero}) async {
    tester.view.physicalSize = const Size(1080, 2400);
    tester.view.devicePixelRatio = 2.625;
    addTearDown(tester.view.reset);
    final env = await TestEnv.create(locale: 'tr');
    await env.auth.signInWithEmail('demo@arkada.app', 'demo1234');
    final at = offsetMeters(_me, 850, 850); // ~1,2 km kuzeydoğu
    await env.db.doc('locations/u_ayse').set(UserLocation(
          uid: 'u_ayse',
          point: at,
          updatedAt: DateTime.now().subtract(age),
          speedMps: speed,
        ).toMap());
    await tester.pumpWidget(env.wrap(
      const Scaffold(body: FriendSheet(uid: 'u_ayse')),
      locale: 'tr',
      overrides: [locationTrackerProvider.overrideWith(_FixedTracker.new)],
    ));
    await tester.pumpAndSettle();
  }

  String where(WidgetTester tester) =>
      tester.widget<Text>(find.byKey(const Key('friend-sheet-where'))).data!;

  testWidgets('kartta uzaklık, yön ve "yürüyor"', (tester) async {
    await show(tester, 1.4);
    expect(where(tester), '1,2 km kuzeydoğuda · 🚶 yürüyor');
  });

  testWidgets('araçta', (tester) async {
    await show(tester, 12);
    expect(where(tester), endsWith('· 🚗 araçta'));
  });

  testWidgets('duruyorsa hareket yazılmaz', (tester) async {
    await show(tester, 0);
    expect(where(tester), '1,2 km kuzeydoğuda');
  });

  testWidgets('eski konumda hareket yazılmaz', (tester) async {
    await show(tester, 1.4, age: const Duration(minutes: 5));
    expect(where(tester), '1,2 km kuzeydoğuda');
  });
}
