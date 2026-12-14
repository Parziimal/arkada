// D117: navigasyonda sesli yönlendirme. Varsayılan kapalı; üst çubuktaki
// hoparlörle açılır, seçim hatırlanır.
import 'package:arkada/core/device/speech.dart';
import 'package:arkada/core/geo/geo.dart';
import 'package:arkada/core/location/upload_policy.dart';
import 'package:arkada/core/places/place.dart';
import 'package:arkada/core/routing/route_service.dart';
import 'package:arkada/features/navigation/navigation_screen.dart';
import 'package:arkada/state/location_tracker.dart';
import 'package:arkada/state/providers.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:maplibre_gl/maplibre_gl.dart' show MapLibrePlatform;
import 'package:material_ui/material_ui.dart';

import 'fake_map_platform.dart';
import 'helpers.dart';

const _start = GeoPoint(40.9876, 29.0287);
final _corner = offsetMeters(_start, 0, 350);
final _end = offsetMeters(_start, 200, 350);

class _Route implements RouteService {
  @override
  String get name => 'fake';
  @override
  Future<RouteResult> route(GeoPoint from, GeoPoint to, TravelMode mode) async => RouteResult(
        points: [_start, _corner, _end],
        distanceM: 550,
        durationS: 400,
        provider: 'fake',
        steps: [
          const RouteStep(instruction: 'Head north', distanceM: 350, location: _start),
          RouteStep(
            instruction: 'Turn right onto Moda Caddesi',
            distanceM: 200,
            location: _corner,
            maneuver: Maneuver.right,
          ),
          RouteStep(instruction: 'Arrive', distanceM: 0, location: _end),
        ],
      );
}

class _Speaker implements Speaker {
  final said = <(String, String)>[];
  var stops = 0;
  @override
  Future<void> speak(String text, {required String lang}) async => said.add((text, lang));
  @override
  Future<void> stop() async => stops++;
}

class _Movable extends LocationTracker {
  @override
  TrackerState build() => TrackerState(me: LocationSample(point: _start, time: DateTime.now()));

  void moveTo(GeoPoint p) => state = state.copyWith(me: LocationSample(point: p, time: DateTime.now()));
}

Future<void> _settle(WidgetTester tester) async {
  for (var i = 0; i < 12; i++) {
    await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 20)));
    await tester.pump(const Duration(milliseconds: 100));
  }
}

Future<(TestEnv, _Speaker)> _open(WidgetTester tester, {String locale = 'en', bool voice = false}) async {
  tester.view.physicalSize = const Size(1080, 2400);
  tester.view.devicePixelRatio = 2.625;
  addTearDown(tester.view.reset);
  final previousMap = MapLibrePlatform.createInstance;
  MapLibrePlatform.createInstance = FakeMapPlatform.new;
  addTearDown(() => MapLibrePlatform.createInstance = previousMap);
  final env = await TestEnv.create(locale: locale);
  await env.prefs.setBool('onboardingDone', true);
  if (voice) await env.prefs.setBool('navVoice', true);
  await env.auth.signInWithEmail('demo@arkada.app', 'demo1234');
  final speaker = _Speaker();
  await tester.pumpWidget(env.wrap(
    NavigationScreen.place(place: Place(name: 'Kafe', point: _end, category: 'cafe')),
    locale: locale,
    overrides: [
      locationTrackerProvider.overrideWith(_Movable.new),
      routeServiceProvider.overrideWithValue(_Route()),
      speakerProvider.overrideWithValue(speaker),
    ],
  ));
  await _settle(tester);
  return (env, speaker);
}

_Movable _tracker(WidgetTester tester) => ProviderScope.containerOf(
      tester.element(find.byType(NavigationScreen)),
    ).read(locationTrackerProvider.notifier) as _Movable;

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  testWidgets('kapalı başlar; açınca sıradaki adım uzaklıkla, köşeye gelince '
      'talimat; kapatınca susar', (tester) async {
    final (env, speaker) = await _open(tester);
    expect(speaker.said, isEmpty);
    final button = find.byKey(const Key('nav-voice'));
    expect(find.byTooltip('Voice guidance: off'), findsOneWidget);

    await tester.tap(button);
    await _settle(tester);
    expect(speaker.said, [('In 350 meters, Turn right onto Moda Caddesi', 'en')]);
    expect(env.prefs.getBool('navVoice'), isTrue);
    expect(find.byTooltip('Voice guidance: on'), findsOneWidget);

    // Varsayılan görünüm araç: "şimdi" anonsu köşeye 150 m kala.
    _tracker(tester).moveTo(offsetMeters(_start, 0, 100));
    await _settle(tester);
    expect(speaker.said, hasLength(1), reason: 'yolun ortasında tekrar yok');

    _tracker(tester).moveTo(offsetMeters(_start, 0, 250));
    await _settle(tester);
    expect(speaker.said.last, ('Turn right onto Moda Caddesi', 'en'));

    await tester.tap(button);
    await _settle(tester);
    expect(speaker.stops, greaterThanOrEqualTo(1));
    expect(env.prefs.getBool('navVoice'), isFalse);
    final count = speaker.said.length;
    _tracker(tester).moveTo(_end);
    await _settle(tester);
    expect(speaker.said, hasLength(count), reason: 'kapalıyken varış da söylenmez');
  });

  testWidgets('seçim hatırlanır; Türkçe "350 metre sonra", varışta "Vardın."', (tester) async {
    final (_, speaker) = await _open(tester, locale: 'tr', voice: true);
    expect(speaker.said.first, ('350 metre sonra, Turn right onto Moda Caddesi', 'tr'));
    _tracker(tester).moveTo(offsetMeters(_end, -5, 0));
    await _settle(tester);
    expect(speaker.said.last, ('Vardın.', 'tr'));
    // Ekrandan çıkınca konuşma kesilir.
    await tester.pumpWidget(const SizedBox());
    expect(speaker.stops, 1);
  });

  testWidgets('üst çubukta ok ve kalan uzaklık; rotadan çıkınca "Rerouting." (D119)',
      (tester) async {
    final (_, speaker) = await _open(tester, voice: true);
    final icon = tester.widget<Icon>(find.byKey(const Key('nav-maneuver')));
    expect(icon.icon, Icons.turn_right);
    expect(
      find.text('350 m · Turn right onto Moda Caddesi', findRichText: true),
      findsOneWidget,
    );
    _tracker(tester).moveTo(offsetMeters(_start, 0, 100));
    await _settle(tester);
    expect(
      find.text('250 m · Turn right onto Moda Caddesi', findRichText: true),
      findsOneWidget,
    );
    expect(speaker.said, hasLength(1));

    // İki hesaplama arası en az 8 sn (oturumun gerçek saati).
    await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 8200)));
    _tracker(tester).moveTo(offsetMeters(_start, -150, 100)); // rotanın 150 m batısı
    await _settle(tester);
    expect(speaker.said.last, ('Rerouting.', 'en'));
    expect(speaker.said, hasLength(2));
  });

  test('yerel kanal yoksa sessizce geçer', () async {
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(const MethodChannel('arkada/speech'), null);
    await const ChannelSpeaker().speak('Merhaba', lang: 'tr');
    await const ChannelSpeaker().stop();
    expect(ChannelSpeaker.languageTag('tr'), 'tr-TR');
    expect(ChannelSpeaker.languageTag('en'), 'en-US');
  });
}
