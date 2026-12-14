// D116: pil durumu. Varsayılan kapalı; açılınca %5'e yuvarlanmış seviye ve
// şarjda mı bilgisi konum belgesine eklenir.
import 'dart:convert';

import 'package:arkada/core/device/battery.dart';
import 'package:arkada/core/geo/geo.dart';
import 'package:arkada/core/location/location_source.dart';
import 'package:arkada/core/location/upload_policy.dart';
import 'package:arkada/data/models/user_location.dart';
import 'package:arkada/features/friends/friend_sheet.dart';
import 'package:arkada/features/friends/friends_screen.dart';
import 'package:arkada/features/map/home_map_screen.dart';
import 'package:arkada/features/settings/settings_screen.dart';
import 'package:arkada/state/location_tracker.dart';
import 'package:arkada/state/providers.dart';
import 'package:arkada/state/settings_controller.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:maplibre_gl/maplibre_gl.dart' show MapLibrePlatform;
import 'package:material_ui/material_ui.dart';

import '../widgets/fake_map_platform.dart';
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

class _FakeBattery implements BatterySource {
  int reads = 0;
  BatteryReading? value = const BatteryReading(level: 35, charging: false);
  @override
  Future<BatteryReading?> read() async {
    reads++;
    return value;
  }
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
  TestWidgetsFlutterBinding.ensureInitialized();

  test('%5\'e yuvarlanır, sınırlar korunur', () {
    expect(BatteryReading.round(37), 35);
    expect(BatteryReading.round(38), 40);
    expect(BatteryReading.round(12), 10);
    expect(BatteryReading.round(13), 15);
    expect(BatteryReading.round(0), 0);
    expect(BatteryReading.round(100), 100);
    expect(BatteryReading.round(-3), 0);
    expect(BatteryReading.round(140), 100);
  });

  test('belgeye ikisi birlikte yazılır; bozuk değer okunmaz; düşük pil', () {
    final at = DateTime(2026, 12, 14, 9);
    final loc = UserLocation(
      uid: 'u',
      point: _me,
      updatedAt: at,
      battery: const BatteryReading(level: 15, charging: false),
    );
    final m = loc.toMap();
    expect(m['battery'], 15);
    expect(m['charging'], false);
    final back = UserLocation.fromMap('u', m);
    expect(back.battery, const BatteryReading(level: 15, charging: false));
    expect(back.lowBattery, isTrue);
    expect(UserLocation(uid: 'u', point: _me, updatedAt: at).toMap().containsKey('battery'), isFalse);
    expect(UserLocation.fromMap('u', {...m, 'charging': true}).lowBattery, isFalse, reason: 'şarjda');
    expect(UserLocation.fromMap('u', {...m, 'battery': 20}).lowBattery, isFalse);
    expect(UserLocation.fromMap('u', {...m, 'battery': 150}).battery, isNull);
    expect(UserLocation.fromMap('u', {...m, 'battery': '50'}).battery, isNull);
  });

  test('eklentiden okuma: yuvarlar, şarj / dolu = şarjda; hata olursa null', () async {
    const channel = MethodChannel('dev.fluttercommunity.plus/battery');
    final messenger = TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
    var level = 37;
    var state = 'discharging';
    messenger.setMockMethodCallHandler(channel, (call) async => switch (call.method) {
          'getBatteryLevel' => level,
          'getBatteryState' => state,
          _ => null,
        });
    addTearDown(() => messenger.setMockMethodCallHandler(channel, null));
    final source = PlusBatterySource();
    expect(await source.read(), const BatteryReading(level: 35, charging: false));
    state = 'full';
    level = 100;
    expect(await source.read(), const BatteryReading(level: 100, charging: true));
    state = 'charging';
    expect((await source.read())!.charging, isTrue);
    level = -1; // bazı emülatörler
    expect(await source.read(), isNull);
    messenger.setMockMethodCallHandler(channel, (call) async => throw PlatformException(code: 'x'));
    expect(await source.read(), isNull);
  });

  testWidgets('varsayılan kapalı: pil okunmaz, yazılmaz; açınca hemen gider, '
      'kapatınca hemen kalkar', (tester) async {
    final env = await TestEnv.create();
    await env.auth.signInWithEmail('demo@arkada.app', 'demo1234');
    final battery = _FakeBattery();
    late WidgetRef ref;
    await tester.pumpWidget(env.wrap(
      Consumer(builder: (context, r, _) {
        ref = r;
        r.watch(currentUidProvider);
        return const SizedBox();
      }),
      overrides: [
        locationSourceProvider.overrideWithValue(_Quiet()),
        batterySourceProvider.overrideWithValue(battery),
      ],
    ));
    await _settle(tester);
    Future<Map<String, dynamic>> loc() async =>
        (await env.db.doc('locations/u_demo').get()).data()!;
    await tester.runAsync(() => ref
        .read(locationTrackerProvider.notifier)
        .injectSample(LocationSample(point: _me, time: DateTime.now())));
    await _settle(tester);
    expect((await tester.runAsync(loc))!.containsKey('battery'), isFalse);
    expect(battery.reads, 0, reason: 'kapalıyken pil hiç okunmaz');

    ref.read(settingsProvider.notifier).setShareBattery(true);
    expect(env.prefs.getBool('shareBattery'), isTrue);
    await _settle(tester);
    var d = (await tester.runAsync(loc))!;
    expect(d['battery'], 35);
    expect(d['charging'], false);

    ref.read(settingsProvider.notifier).setShareBattery(false);
    await _settle(tester);
    d = (await tester.runAsync(loc))!;
    expect(d.containsKey('battery'), isFalse);
    expect(d.containsKey('charging'), isFalse);
  });

  testWidgets('kartta "⚡ %85 · şarjda"; düşük pil listede ve haritada 🔋', (tester) async {
    tester.view.physicalSize = const Size(1080, 2400);
    tester.view.devicePixelRatio = 2.625;
    addTearDown(tester.view.reset);
    final env = await TestEnv.create(locale: 'tr');
    await env.auth.signInWithEmail('demo@arkada.app', 'demo1234');
    // Ayşe seed'de %85, şarjda.
    await tester.pumpWidget(env.wrap(
      const Scaffold(body: FriendSheet(uid: 'u_ayse')),
      locale: 'tr',
      overrides: [locationTrackerProvider.overrideWith(_AtMe.new)],
    ));
    await _settle(tester);
    expect(tester.widget<Text>(find.byKey(const Key('friend-sheet-where'))).data,
        endsWith(' · ⚡ %85 · şarjda'));

    // Can: pili %10, şarjda değil, durumu yok.
    await env.db.doc('locations/u_can').update({'battery': 10, 'charging': false, 'speed': 0});
    await tester.pumpWidget(const SizedBox());
    await tester.pumpWidget(env.wrap(
      const FriendsScreen(),
      locale: 'tr',
      overrides: [locationTrackerProvider.overrideWith(_AtMe.new)],
    ));
    await _settle(tester);
    expect(tester.widget<Text>(find.byKey(const Key('friend-where-u_can'))).data,
        startsWith('🔋 %10 · '));
    // Şarjdaki Ayşe'nin listede pili yazmaz.
    expect(tester.widget<Text>(find.byKey(const Key('friend-where-u_ayse'))).data,
        isNot(contains('%85')));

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
    String badge(String uid) => state.debugLayers!.debugImageSignatures.entries
        .firstWhere((e) => e.key.startsWith('avatar-$uid-'))
        .value
        .split('|')[6];
    expect(badge('u_can'), '🔋');
    expect(badge('u_ayse'), isNot('🔋'));
    expect(jsonEncode(map.geoJsonWrites.values.last), isNot(contains('battery')),
        reason: 'harita verisine pil yazılmaz');
  });

  testWidgets('ayarlarda anahtar: kapalı başlar, dokununca açılır', (tester) async {
    final env = await TestEnv.create();
    await env.auth.signInWithEmail('demo@arkada.app', 'demo1234');
    await tester.pumpWidget(env.wrap(
      const SettingsScreen(),
      overrides: [
        locationSourceProvider.overrideWithValue(_Quiet()),
        batterySourceProvider.overrideWithValue(_FakeBattery()),
      ],
    ));
    await tester.pumpAndSettle();
    final tile = find.byKey(const Key('share-battery'));
    await tester.scrollUntilVisible(tile, 200, scrollable: find.byType(Scrollable).first);
    await tester.pumpAndSettle();
    expect(tester.widget<SwitchListTile>(tile).value, isFalse);
    expect(find.text('Share my battery level'), findsOneWidget);
    await tester.tap(tile);
    await tester.pumpAndSettle();
    expect(tester.widget<SwitchListTile>(tile).value, isTrue);
    expect(env.prefs.getBool('shareBattery'), isTrue);
  });
}
