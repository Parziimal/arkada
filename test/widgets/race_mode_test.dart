import 'package:arkada/core/location/location_source.dart';
import 'package:arkada/core/location/upload_policy.dart';
import 'package:arkada/data/repositories/meetup_repository.dart';
import 'package:arkada/features/map/home_map_screen.dart';
import 'package:arkada/features/meetups/create_meetup_sheet.dart';
import 'package:arkada/features/meetups/meetup_detail_screen.dart';
import 'package:arkada/features/meetups/meetups_screen.dart';
import 'package:arkada/state/providers.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:maplibre_gl/maplibre_gl.dart' hide LocationSource;

import 'helpers.dart';
import 'fake_map_platform.dart';

class _QuietLocation implements LocationSource {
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

Future<void> _settle(WidgetTester tester, {int rounds = 10}) async {
  for (var i = 0; i < rounds; i++) {
    await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 20)));
    await tester.pump(const Duration(milliseconds: 100));
  }
}

const _point = raceMeetupPoint;

/// D67: yarış modu — oluşturma, sıralama, bildirim.
void main() {
  setUp(rootBundle.clear);

  Future<TestEnv> signedIn(WidgetTester tester, {String locale = 'en'}) async {
    tester.view.physicalSize = const Size(1080, 2400);
    tester.view.devicePixelRatio = 2.625;
    addTearDown(tester.view.reset);
    final env = await TestEnv.create(locale: locale);
    await env.prefs.setBool('onboardingDone', true);
    await env.auth.signInWithEmail('demo@arkada.app', 'demo1234');
    return env;
  }

  double top(WidgetTester tester, String uid) =>
      tester.getTopLeft(find.byKey(Key('participant-$uid'))).dy;

  testWidgets('oluştururken yarış modu seçilir ve güvenlik notu görünür', (tester) async {
    final env = await signedIn(tester);
    await tester.pumpWidget(env.wrap(Builder(
      builder: (context) => Scaffold(
        body: Center(
          child: TextButton(
            onPressed: () => Navigator.of(context).push(MaterialPageRoute<void>(
              builder: (_) => const Scaffold(body: CreateMeetupSheet(point: _point)),
            )),
            child: const Text('aç'),
          ),
        ),
      ),
    )));
    await tester.tap(find.text('aç'));
    await _settle(tester);
    expect(find.text('Drive safely: no speeding, follow traffic rules.', findRichText: true),
        findsNothing);

    await tester.tap(find.byKey(const Key('invite-u_ayse')));
    await tester.ensureVisible(find.byKey(const Key('race-mode')));
    await tester.tap(find.byKey(const Key('race-mode')));
    await tester.pump();
    expect(find.textContaining('Drive safely'), findsOneWidget);
    await tester.ensureVisible(find.byKey(const Key('create-meetup')));
    await tester.tap(find.byKey(const Key('create-meetup')));
    await _settle(tester);

    final docs = (await env.db.collection('meetups').where('ownerId', isEqualTo: 'u_demo').get()).docs;
    expect(docs, hasLength(1));
    expect(docs.single.data()['race'], isTrue);
    expect(docs.single.data()['arrivals'], isEmpty);
  });

  testWidgets('yarış sıralaması: madalyalar, varış saati, ilkine fark, yoldakiler ETA\'ya göre',
      (tester) async {
    final env = await signedIn(tester);
    await seedRaceMeetup(env);
    await tester.pumpWidget(env.wrap(
      const MeetupDetailScreen(meetupId: 'r1'),
      overrides: [locationSourceProvider.overrideWithValue(_QuietLocation())],
    ));
    await _settle(tester);

    expect(find.text('2 of 4 arrived'), findsOneWidget);
    expect(find.text('🥇 Ayşe Yılmaz arrived first · 6:42 PM'), findsOneWidget);
    expect(find.text('Drive safely: no speeding, follow traffic rules.'), findsOneWidget);
    expect(find.text('🥇 Ayşe Yılmaz'), findsOneWidget);
    expect(find.text('Arrived 6:42 PM'), findsOneWidget);
    expect(find.text('🥈 Mehmet Kaya'), findsOneWidget);
    expect(find.text('Arrived 6:45 PM · +3 min 20 s'), findsOneWidget);
    expect(find.text('1.2 km · 3 min'), findsOneWidget);
    expect(find.text('No info yet'), findsOneWidget);
    expect(find.text('Declined'), findsOneWidget);

    // Sıra: Ayşe, Mehmet, Can (yolda), ben (bilgi yok), Deniz (gelmiyor).
    final order = ['u_ayse', 'u_mehmet', 'u_can', 'u_demo', 'u_deniz'];
    for (var i = 1; i < order.length; i++) {
      await tester.ensureVisible(find.byKey(Key('participant-${order[i]}')));
      await tester.pump();
      expect(top(tester, order[i - 1]) < top(tester, order[i]), isTrue,
          reason: '${order[i - 1]} ${order[i]}\'den önce');
    }

    // Can varınca 3. olur.
    await MeetupRepository(env.db).markArrived('r1', 'u_can');
    await _settle(tester);
    expect(find.text('3 of 4 arrived'), findsOneWidget);
    expect(find.textContaining('🥉 Can Öztürk'), findsOneWidget);
  });

  testWidgets('Türkçe: varış saati 24 saat, fark "dk sn"', (tester) async {
    final env = await signedIn(tester, locale: 'tr');
    await seedRaceMeetup(env);
    await tester.pumpWidget(env.wrap(
      const MeetupDetailScreen(meetupId: 'r1'),
      locale: 'tr',
      overrides: [locationSourceProvider.overrideWithValue(_QuietLocation())],
    ));
    await _settle(tester);
    expect(find.text('4 kişiden 2 kişi vardı'), findsOneWidget);
    expect(find.text('🥇 İlk Ayşe Yılmaz geldi · 18:42'), findsOneWidget);
    expect(find.text('Varış 18:45 · +3 dk 20 sn'), findsOneWidget);
  });

  testWidgets('normal buluşmada varış saati görünür ama madalya ve yarış kartı yok', (tester) async {
    final env = await signedIn(tester);
    await seedRaceMeetup(env, race: false);
    await tester.pumpWidget(env.wrap(
      const MeetupDetailScreen(meetupId: 'r1'),
      overrides: [locationSourceProvider.overrideWithValue(_QuietLocation())],
    ));
    await _settle(tester);
    expect(find.byKey(const Key('race-card')), findsNothing);
    expect(find.text('Ayşe Yılmaz'), findsOneWidget);
    expect(find.text('Arrived 6:42 PM'), findsOneWidget);
    expect(find.text('Arrived 6:45 PM'), findsOneWidget);
    expect(top(tester, 'u_ayse') < top(tester, 'u_mehmet'), isTrue);
  });

  testWidgets('listede yarış etiketi; ana ekranda biri varınca kısa bildirim', (tester) async {
    final env = await signedIn(tester);
    final previousMap = MapLibrePlatform.createInstance;
    MapLibrePlatform.createInstance = FakeMapPlatform.new;
    addTearDown(() => MapLibrePlatform.createInstance = previousMap);
    await seedRaceMeetup(env);

    await tester.pumpWidget(env.wrap(
      const MeetupsScreen(),
      overrides: [locationSourceProvider.overrideWithValue(_QuietLocation())],
    ));
    await _settle(tester);
    expect(find.textContaining('🏁 Race mode'), findsOneWidget);

    await tester.pumpWidget(env.wrap(
      const HomeMapScreen(),
      overrides: [locationSourceProvider.overrideWithValue(_QuietLocation())],
    ));
    await _settle(tester, rounds: 20);
    // Açılışta eski varışlar bildirilmez.
    expect(find.byKey(const Key('race-snack')), findsNothing);
    // Varış bildirimiyle birlikte orta titreşim (D100).
    final haptics = <Object?>[];
    tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
      SystemChannels.platform,
      (call) async {
        if (call.method == 'HapticFeedback.vibrate') haptics.add(call.arguments);
        return null;
      },
    );
    addTearDown(() => tester.binding.defaultBinaryMessenger
        .setMockMethodCallHandler(SystemChannels.platform, null));

    await MeetupRepository(env.db).markArrived('r1', 'u_can');
    await _settle(tester);
    expect(find.text('🏁 Can Öztürk arrived — #3'), findsOneWidget);
    expect(haptics, ['HapticFeedbackType.mediumImpact']);
    await tester.pump(const Duration(seconds: 5));
    await tester.pumpAndSettle();

    await MeetupRepository(env.db).markArrived('r1', 'u_demo');
    await _settle(tester);
    expect(find.text('🏁 You arrived — #4'), findsOneWidget);
    await tester.pump(const Duration(seconds: 5));
    await tester.pumpAndSettle();
  });

  // D112: herkes varınca bir kez konfeti, titreşim ve "Herkes geldi".
  for (final reduce in [false, true]) {
    testWidgets('herkes varınca ${reduce ? 'konfetisiz ("animasyonları kaldır")' : 'bir kez konfeti'}',
        (tester) async {
      if (reduce) {
        tester.platformDispatcher.accessibilityFeaturesTestValue =
            const FakeAccessibilityFeatures(disableAnimations: true);
        addTearDown(tester.platformDispatcher.clearAccessibilityFeaturesTestValue);
      }
      final haptics = <String>[];
      tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(SystemChannels.platform, (call) async {
        if (call.method == 'HapticFeedback.vibrate') haptics.add('${call.arguments}');
        return null;
      });
      addTearDown(() =>
          tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(SystemChannels.platform, null));
      final env = await signedIn(tester);
      await seedRaceMeetup(env);
      Widget detail() => Builder(
            builder: (context) => Scaffold(
              body: Center(
                child: TextButton(
                  onPressed: () => Navigator.of(context).push(MaterialPageRoute<void>(
                    builder: (_) => const MeetupDetailScreen(meetupId: 'r1'),
                  )),
                  child: const Text('aç'),
                ),
              ),
            ),
          );
      await tester.pumpWidget(env.wrap(
        detail(),
        overrides: [locationSourceProvider.overrideWithValue(_QuietLocation())],
      ));
      await tester.tap(find.text('aç'));
      await _settle(tester);
      expect(find.byKey(const Key('race-all-here')), findsNothing);
      expect(find.byKey(const Key('confetti')), findsNothing);

      await MeetupRepository(env.db).markArrived('r1', 'u_can');
      await MeetupRepository(env.db).markArrived('r1', 'u_demo');
      await _settle(tester, rounds: 3);
      expect(find.text('4 of 4 arrived'), findsOneWidget);
      expect(find.text("🎉 Everyone's here!"), findsOneWidget);
      expect(find.byKey(const Key('confetti')), reduce ? findsNothing : findsOneWidget);
      expect(haptics, contains('HapticFeedbackType.mediumImpact'));

      // Yağmur kısa sürer, sonra kalkar.
      await tester.pump(const Duration(seconds: 2));
      await tester.pump();
      expect(find.byKey(const Key('confetti')), findsNothing);

      // Ekrana yeniden gelince bir daha kutlanmaz.
      haptics.clear();
      await tester.pageBack();
      await tester.pumpAndSettle();
      await tester.tap(find.text('aç'));
      await _settle(tester, rounds: 3);
      expect(find.text("🎉 Everyone's here!"), findsOneWidget);
      expect(find.byKey(const Key('confetti')), findsNothing);
      expect(haptics, isEmpty);
    });
  }
}
