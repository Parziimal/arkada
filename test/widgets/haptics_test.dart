import 'package:arkada/core/geo/geo.dart';
import 'package:arkada/core/location/upload_policy.dart';
import 'package:arkada/core/places/place.dart';
import 'package:arkada/features/friends/friend_sheet.dart';
import 'package:arkada/features/friends/friends_screen.dart';
import 'package:arkada/features/navigation/navigation_screen.dart';
import 'package:arkada/state/location_tracker.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:maplibre_gl/maplibre_gl.dart';

import 'helpers.dart';
import 'fake_map_platform.dart';

/// Konumum sabit bir noktada (navigasyon varış testi).
class _FixedTracker extends LocationTracker {
  _FixedTracker(this.point);

  final GeoPoint point;

  @override
  TrackerState build() => TrackerState(me: LocationSample(point: point, time: DateTime.now()));
}

/// Dokunsal geri bildirim (GELISTIRME_PLANI §4.7, D90): platform kanalına
/// giden titreşim çağrılarını kaydeder.
List<String> _recordHaptics(WidgetTester tester) {
  final calls = <String>[];
  tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
    SystemChannels.platform,
    (call) async {
      if (call.method == 'HapticFeedback.vibrate') calls.add('${call.arguments}');
      return null;
    },
  );
  addTearDown(() => tester.binding.defaultBinaryMessenger
      .setMockMethodCallHandler(SystemChannels.platform, null));
  return calls;
}

void main() {
  testWidgets('arkadaşlık isteğini kabul: hafif titreşim', (tester) async {
    final env = await TestEnv.create();
    await env.auth.signInWithEmail('demo@arkada.app', 'demo1234');
    final haptics = _recordHaptics(tester);
    await tester.pumpWidget(env.wrap(const FriendsScreen()));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('accept-u_deniz')));
    await tester.pumpAndSettle();
    expect(haptics, ['HapticFeedbackType.lightImpact']);
  });

  testWidgets('"Geliyorum": hafif titreşim', (tester) async {
    final env = await TestEnv.create();
    await env.auth.signInWithEmail('demo@arkada.app', 'demo1234');
    final haptics = _recordHaptics(tester);
    await tester.pumpWidget(env.wrap(const Scaffold(body: FriendSheet(uid: 'u_mehmet'))));
    await tester.pumpAndSettle();
    final coming = find.byKey(const Key('reply-coming'));
    await tester.ensureVisible(coming);
    await tester.tap(coming);
    await tester.pumpAndSettle();
    expect(haptics, ['HapticFeedbackType.lightImpact']);
  });

  testWidgets('navigasyonda varınca bir kez güçlü titreşim (D100)', (tester) async {
    tester.view.physicalSize = const Size(1080, 2400);
    tester.view.devicePixelRatio = 2.625;
    addTearDown(tester.view.reset);
    final previousMap = MapLibrePlatform.createInstance;
    MapLibrePlatform.createInstance = FakeMapPlatform.new;
    addTearDown(() => MapLibrePlatform.createInstance = previousMap);
    final env = await TestEnv.create();
    await env.prefs.setBool('onboardingDone', true);
    await env.auth.signInWithEmail('demo@arkada.app', 'demo1234');
    const here = GeoPoint(40.9925, 29.0320);
    // Hedef 10 m ötede: varış yarıçapının (30 m) içinde.
    const place = Place(name: 'Kafe', point: GeoPoint(40.99259, 29.0320), category: 'cafe');
    final haptics = _recordHaptics(tester);
    await tester.pumpWidget(env.wrap(
      const NavigationScreen.place(place: place),
      overrides: [locationTrackerProvider.overrideWith(() => _FixedTracker(here))],
    ));
    for (var i = 0; i < 20; i++) {
      await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 20)));
      await tester.pump(const Duration(milliseconds: 100));
    }
    final state = tester.state<NavigationScreenState>(find.byType(NavigationScreen));
    expect(state.debugSnapshot.arrived, isTrue);
    expect(haptics, ['HapticFeedbackType.heavyImpact']);
  });
}
