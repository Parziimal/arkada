// D131: pil tasarrufu arka planda paylaşımı kesmesin.
import 'package:arkada/core/device/battery_optimization.dart';
import 'package:arkada/core/location/location_source.dart';
import 'package:arkada/core/location/upload_policy.dart';
import 'package:arkada/features/settings/settings_screen.dart';
import 'package:arkada/state/providers.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import 'helpers.dart';

class _Location implements LocationSource {
  @override
  Future<LocationAccess> checkAccess() async => LocationAccess.always;
  @override
  Future<LocationAccess> requestAccess({bool background = false}) async => LocationAccess.always;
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

class _Battery implements BatteryOptimization {
  _Battery(this.current);
  BatteryStatus current;
  var opened = 0;
  @override
  Future<BatteryStatus> status() async => current;
  @override
  Future<bool> openSettings() async {
    opened++;
    return true;
  }
}

void main() {
  test('üretici adından telefon markası', () {
    expect(vendorOf('Xiaomi'), PhoneVendor.xiaomi);
    expect(vendorOf('Redmi'), PhoneVendor.xiaomi);
    expect(vendorOf('POCO'), PhoneVendor.xiaomi);
    expect(vendorOf('samsung'), PhoneVendor.samsung);
    expect(vendorOf('HUAWEI'), PhoneVendor.huawei);
    expect(vendorOf('HONOR'), PhoneVendor.huawei);
    expect(vendorOf('OnePlus'), PhoneVendor.oppo);
    expect(vendorOf('realme'), PhoneVendor.oppo);
    expect(vendorOf('vivo'), PhoneVendor.vivo);
    expect(vendorOf('Google'), PhoneVendor.other);
    expect(vendorOf(''), PhoneVendor.other);
  });

  group('yerel kanal', () {
    TestWidgetsFlutterBinding.ensureInitialized();
    const channel = MethodChannel('arkada/battery');
    final messenger = TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
    tearDown(() {
      messenger.setMockMethodCallHandler(channel, null);
      debugDefaultTargetPlatformOverride = null;
    });

    test('Android: durum okunur, ayar açılır', () async {
      final calls = <String>[];
      messenger.setMockMethodCallHandler(channel, (call) async {
        calls.add(call.method);
        return call.method == 'status'
            ? {'optimized': true, 'restricted': false, 'manufacturer': 'samsung'}
            : true;
      });
      const b = ChannelBatteryOptimization();
      final s = await b.status();
      expect((s.optimized, s.restricted, s.vendor, s.limitsSharing),
          (true, false, PhoneVendor.samsung, true));
      expect(await b.openSettings(), isTrue);
      expect(calls, ['status', 'open']);
    });

    test('kanal yoksa ya da iOS\'ta uyarı yok', () async {
      const b = ChannelBatteryOptimization();
      expect((await b.status()).limitsSharing, isFalse);
      expect(await b.openSettings(), isFalse);
      messenger.setMockMethodCallHandler(channel, (_) async => {'optimized': true});
      debugDefaultTargetPlatformOverride = TargetPlatform.iOS;
      expect((await b.status()).limitsSharing, isFalse);
    });
  });

  Future<(TestEnv, _Battery)> open(
    WidgetTester tester,
    BatteryStatus status, {
    Map<String, Object> prefs = const {},
  }) async {
    tester.view.physicalSize = const Size(1080, 2400);
    tester.view.devicePixelRatio = 2.625;
    addTearDown(tester.view.reset);
    final env = await TestEnv.create();
    for (final e in prefs.entries) {
      await env.prefs.setBool(e.key, e.value as bool);
    }
    await env.auth.signInWithEmail('demo@arkada.app', 'demo1234');
    final battery = _Battery(status);
    await tester.pumpWidget(env.wrap(const SettingsScreen(), overrides: [
      locationSourceProvider.overrideWithValue(_Location()),
      batteryOptimizationProvider.overrideWithValue(battery),
    ]));
    await tester.pumpAndSettle();
    return (env, battery);
  }

  Future<void> showWarning(WidgetTester tester) => tester.scrollUntilVisible(
        find.byKey(const Key('battery-warning')).hitTestable(),
        200,
        scrollable: find.byType(Scrollable).first,
      );

  testWidgets('kısıtlıysa uyarı; adımlar telefona göre; ayarı açıp dönünce kaybolur',
      (tester) async {
    final (_, battery) = await open(
      tester,
      const BatteryStatus(optimized: true, manufacturer: 'Xiaomi'),
    );
    await showWarning(tester);
    expect(find.text('Battery saver may stop sharing'), findsOneWidget);
    expect(find.text('Exempt Arkada from battery restrictions'), findsOneWidget);

    await tester.tap(find.byKey(const Key('battery-warning')));
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('battery-guide')), findsOneWidget);
    expect(find.textContaining('App info → Battery → Unrestricted'), findsOneWidget);
    expect(find.textContaining('Xiaomi, Redmi, POCO'), findsOneWidget);
    expect(find.textContaining('Samsung:'), findsNothing);
    expect(find.textContaining("Don't swipe Arkada away"), findsOneWidget);

    await tester.tap(find.byKey(const Key('battery-open-settings')));
    await tester.pumpAndSettle();
    expect(battery.opened, 1);
    expect(find.byKey(const Key('battery-guide')), findsNothing);

    // Kullanıcı sistem ayarında muaf tuttu, uygulamaya döndü.
    battery.current = const BatteryStatus(manufacturer: 'Xiaomi');
    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.inactive);
    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.hidden);
    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.paused);
    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.hidden);
    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.inactive);
    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('battery-warning')), findsNothing);
  });

  testWidgets('"Kısıtlanmış" ayrıca söylenir; bilinmeyen telefonda yalnız genel adım',
      (tester) async {
    await open(tester, const BatteryStatus(restricted: true, manufacturer: 'Google'));
    await showWarning(tester);
    expect(find.textContaining('restricts Arkada in the background'), findsOneWidget);
    await tester.tap(find.byKey(const Key('battery-warning')));
    await tester.pumpAndSettle();
    for (final brand in ['Xiaomi', 'Samsung', 'Huawei', 'OPPO', 'vivo:']) {
      expect(find.textContaining(brand), findsNothing, reason: brand);
    }
    expect(find.textContaining('dontkillmyapp.com'), findsOneWidget);
  });

  testWidgets('arka planda paylaşım kapalıysa, hayalet moddaysa ya da kısıtlama yoksa satır yok',
      (tester) async {
    for (final (status, prefs) in [
      (const BatteryStatus(optimized: true), {'backgroundSharing': false}),
      (const BatteryStatus(optimized: true), {'ghost': true}),
      (BatteryStatus.none, const <String, bool>{}),
    ]) {
      await open(tester, status, prefs: prefs);
      expect(find.byKey(const Key('battery-warning'), skipOffstage: false), findsNothing,
          reason: '$status $prefs');
      await tester.pumpWidget(const SizedBox());
    }
  });
}
