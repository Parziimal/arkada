// D134: süreli hayalet mod (1 saat, 3 saat, sabaha kadar). Süre dolunca
// kendiliğinden kapanır; uygulama arka plandayken konum akışı yeniden
// kurulmaz (D35), ön plana dönünce kurulur.
import 'package:arkada/core/geo/geo.dart';
import 'package:arkada/core/location/upload_policy.dart';
import 'package:arkada/features/map/home_map_screen.dart';
import 'package:arkada/features/settings/settings_screen.dart';
import 'package:arkada/features/sharing/ghost_duration.dart';
import 'package:arkada/state/location_tracker.dart';
import 'package:arkada/state/providers.dart';
import 'package:arkada/state/settings_controller.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:maplibre_gl/maplibre_gl.dart' show MapLibrePlatform;
import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../widgets/fake_map_platform.dart';
import '../widgets/helpers.dart';
import 'location_tracker_test.dart' show CountingSource, setLifecycle;

void main() {
  test('bitiş: 1 saat, 3 saat, sabaha (08:00) kadar, ben kapatana kadar', () {
    final evening = DateTime(2026, 12, 31, 22, 15);
    expect(ghostEnd(GhostDuration.hour, evening), DateTime(2026, 12, 31, 23, 15));
    expect(ghostEnd(GhostDuration.threeHours, evening), DateTime(2027, 1, 1, 1, 15));
    expect(ghostEnd(GhostDuration.morning, evening), DateTime(2027, 1, 1, 8));
    expect(ghostEnd(GhostDuration.morning, DateTime(2026, 12, 14, 6, 30)),
        DateTime(2026, 12, 14, 8), reason: 'sabah 8\'den önce: aynı sabah');
    expect(ghostEnd(GhostDuration.morning, DateTime(2026, 12, 14, 8)),
        DateTime(2026, 12, 15, 8));
    expect(ghostEnd(GhostDuration.untilOff, evening), isNull);
  });

  Future<ProviderContainer> container(Map<String, Object> prefs) async {
    SharedPreferences.setMockInitialValues(prefs);
    final c = ProviderContainer(overrides: [
      sharedPrefsProvider.overrideWithValue(await SharedPreferences.getInstance()),
    ]);
    addTearDown(c.dispose);
    return c;
  }

  test('süreyle açılır, telefonda saklanır; kapatınca süre de silinir', () async {
    final c = await container({});
    final until = DateTime.now().add(const Duration(hours: 1));
    c.read(settingsProvider.notifier).setGhostMode(true, until: until);
    expect(c.read(settingsProvider).ghostMode, isTrue);
    expect(c.read(settingsProvider).ghostUntil, until);
    final prefs = c.read(sharedPrefsProvider);
    expect(prefs.getInt('ghostUntil'), until.millisecondsSinceEpoch);

    // Süresiz açmak süreyi siler.
    c.read(settingsProvider.notifier).setGhostMode(true);
    expect(c.read(settingsProvider).ghostUntil, isNull);
    expect(prefs.containsKey('ghostUntil'), isFalse);

    c.read(settingsProvider.notifier).setGhostMode(true, until: until);
    c.read(settingsProvider.notifier).setGhostMode(false);
    expect(c.read(settingsProvider).ghostUntil, isNull);
    expect(prefs.containsKey('ghostUntil'), isFalse);
  });

  test('uygulama kapalıyken süre dolduysa açılışta hayalet mod kapalı', () async {
    final past = DateTime.now().subtract(const Duration(minutes: 5));
    final c = await container({'ghost': true, 'ghostUntil': past.millisecondsSinceEpoch});
    expect(c.read(settingsProvider).ghostMode, isFalse);
    expect(c.read(settingsProvider).ghostUntil, isNull);
    expect(c.read(sharedPrefsProvider).getBool('ghost'), isFalse);

    final future = DateTime.now().add(const Duration(hours: 2));
    final d = await container({'ghost': true, 'ghostUntil': future.millisecondsSinceEpoch});
    expect(d.read(settingsProvider).ghostMode, isTrue);
    expect(d.read(settingsProvider).ghostUntil!.millisecondsSinceEpoch,
        future.millisecondsSinceEpoch);
  });

  test('süre dolunca kendiliğinden kapanır; araya süresiz açma girerse kapanmaz', () async {
    final c = await container({});
    c.read(settingsProvider.notifier).setGhostMode(
          true,
          until: DateTime.now().add(const Duration(milliseconds: 150)),
        );
    await Future<void>.delayed(const Duration(milliseconds: 300));
    expect(c.read(settingsProvider).ghostMode, isFalse);

    c.read(settingsProvider.notifier).setGhostMode(
          true,
          until: DateTime.now().add(const Duration(milliseconds: 150)),
        );
    c.read(settingsProvider.notifier).setGhostMode(true); // ben kapatana kadar
    await Future<void>.delayed(const Duration(milliseconds: 300));
    expect(c.read(settingsProvider).ghostMode, isTrue);
  });

  testWidgets('Ayarlar: süre seçilince açılır, satırda bitiş saati', (tester) async {
    tester.view.physicalSize = const Size(1080, 2400);
    tester.view.devicePixelRatio = 2.625;
    addTearDown(tester.view.reset);
    final env = await TestEnv.create();
    await env.auth.signInWithEmail('demo@arkada.app', 'demo1234');
    late WidgetRef ref;
    await tester.pumpWidget(env.wrap(
      Consumer(builder: (context, r, _) {
        ref = r;
        return const SettingsScreen();
      }),
      overrides: [
        locationSourceProvider.overrideWithValue(
          CountingSource(LocationSample(point: const GeoPoint(41, 29), time: DateTime.now())),
        ),
      ],
    ));
    await tester.pumpAndSettle();
    final tile = find.byKey(const Key('ghost-timed'));
    expect(find.text('Hide for an hour or until morning; sharing turns back on by itself'),
        findsOneWidget);

    await tester.tap(tile);
    await tester.pumpAndSettle();
    expect(find.text('Hide for how long?'), findsOneWidget);
    expect(find.textContaining('Until morning ('), findsOneWidget);
    final before = DateTime.now();
    await tester.tap(find.byKey(const Key('ghost-for-hour')));
    await tester.pumpAndSettle();
    final s = ref.read(settingsProvider);
    expect(s.ghostMode, isTrue);
    expect(s.ghostUntil!.difference(before).inMinutes, inInclusiveRange(59, 60));
    expect(tester.widget<SwitchListTile>(find.byKey(const Key('ghost-switch'))).value, isTrue);
    final clock = TimeOfDay.fromDateTime(s.ghostUntil!)
        .format(tester.element(find.byType(SettingsScreen)));
    expect(find.text('until $clock'), findsOneWidget);

    // "Ben kapatana kadar": süre kalkar.
    await tester.tap(tile);
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('ghost-for-untilOff')));
    await tester.pumpAndSettle();
    expect(ref.read(settingsProvider).ghostUntil, isNull);
    expect(ref.read(settingsProvider).ghostMode, isTrue);
  });

  testWidgets('arka planda süre dolunca akış yeniden kurulmaz, ön plana dönünce kurulur',
      (tester) async {
    final env = await TestEnv.create();
    await env.auth.signInWithEmail('demo@arkada.app', 'demo1234');
    final source = CountingSource(
      LocationSample(point: const GeoPoint(40.9876, 29.0287), time: DateTime.now()),
    );
    late WidgetRef ref;
    await tester.pumpWidget(env.wrap(
      Consumer(builder: (context, r, _) {
        ref = r;
        return const SizedBox();
      }),
      overrides: [locationSourceProvider.overrideWithValue(source)],
    ));
    await setLifecycle(AppLifecycleState.resumed);
    ref.read(settingsProvider.notifier).setGhostMode(true, until: DateTime(2099));
    // runAsync dışında: kalp atışı zamanlayıcısı testin saatine bağlı kalsın.
    await ref.read(locationTrackerProvider.notifier).start();
    expect(source.opened.last.background, isFalse, reason: 'hayalet modda arka plan servisi yok');
    final opened = source.opened.length;

    await setLifecycle(AppLifecycleState.paused);
    ref.read(settingsProvider.notifier).setGhostMode(false); // süre doldu
    await tester.pump();
    expect(source.opened, hasLength(opened), reason: 'arka planda akış kurulmaz (D35)');

    await setLifecycle(AppLifecycleState.resumed);
    await tester.pump(const Duration(minutes: 1));
    expect(source.opened, hasLength(opened + 1));
    expect(source.opened.last.background, isTrue);
  });

  testWidgets('haritadaki şeritte bitiş saati; dokununca süre seçimi', (tester) async {
    tester.view.physicalSize = const Size(1080, 2400);
    tester.view.devicePixelRatio = 2.625;
    addTearDown(tester.view.reset);
    final previous = MapLibrePlatform.createInstance;
    MapLibrePlatform.createInstance = FakeMapPlatform.new;
    addTearDown(() => MapLibrePlatform.createInstance = previous);
    final env = await TestEnv.create();
    await env.prefs.setBool('onboardingDone', true);
    final until = DateTime.now().add(const Duration(hours: 3));
    await env.prefs.setBool('ghost', true);
    await env.prefs.setInt('ghostUntil', until.millisecondsSinceEpoch);
    await env.auth.signInWithEmail('demo@arkada.app', 'demo1234');
    await tester.pumpWidget(env.wrap(const HomeMapScreen(), overrides: [
      locationSourceProvider.overrideWithValue(
        CountingSource(LocationSample(point: const GeoPoint(41, 29), time: DateTime.now())),
      ),
    ]));
    for (var i = 0; i < 10; i++) {
      await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 20)));
      await tester.pump(const Duration(milliseconds: 100));
    }
    final pill = find.byKey(const Key('ghost-pill'));
    expect(pill, findsOneWidget);
    final clock = TimeOfDay.fromDateTime(until).format(tester.element(pill));
    expect(find.text('👻 Ghost mode is on — nobody sees you · until $clock'), findsOneWidget);
    expect(tester.getSize(pill).height, greaterThanOrEqualTo(48 + 8), reason: 'dokunma hedefi (D57)');
    await tester.tap(pill);
    for (var i = 0; i < 5; i++) {
      await tester.pump(const Duration(milliseconds: 200));
    }
    expect(find.byKey(const Key('ghost-duration-sheet')), findsOneWidget);
  });
}
