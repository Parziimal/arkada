// D122: buluşma sohbeti.
import 'package:arkada/core/geo/geo.dart';
import 'package:arkada/core/location/location_source.dart';
import 'package:arkada/core/location/upload_policy.dart';
import 'package:arkada/data/repositories/safety_repository.dart';
import 'package:arkada/features/meetups/meetup_chat_screen.dart';
import 'package:arkada/features/meetups/meetup_detail_screen.dart';
import 'package:arkada/features/navigation/navigation_screen.dart';
import 'package:arkada/state/location_tracker.dart';
import 'package:arkada/state/providers.dart';
import 'package:cloud_firestore/cloud_firestore.dart' show Timestamp;
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/misc.dart' show Override;
import 'package:flutter_test/flutter_test.dart';
import 'package:maplibre_gl/maplibre_gl.dart' show MapLibrePlatform;
import 'package:material_ui/material_ui.dart';

import 'fake_map_platform.dart';
import 'helpers.dart';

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

const _here = GeoPoint(40.9876, 29.0287);

class _AtHere extends LocationTracker {
  @override
  TrackerState build() => TrackerState(me: LocationSample(point: _here, time: DateTime.now()));
}

class _Unknown extends LocationTracker {
  @override
  TrackerState build() => const TrackerState();
}

Future<void> _settle(WidgetTester tester, {int rounds = 10}) async {
  for (var i = 0; i < rounds; i++) {
    await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 20)));
    await tester.pump(const Duration(milliseconds: 100));
  }
}

void main() {
  setUp(rootBundle.clear);

  Future<TestEnv> signedIn(WidgetTester tester) async {
    tester.view.physicalSize = const Size(1080, 2400);
    tester.view.devicePixelRatio = 2.625;
    addTearDown(tester.view.reset);
    final env = await TestEnv.create();
    await env.prefs.setBool('onboardingDone', true);
    await env.auth.signInWithEmail('demo@arkada.app', 'demo1234');
    return env;
  }

  final overrides = [locationSourceProvider.overrideWithValue(_QuietLocation())];

  testWidgets('ayrıntıda okunmamış sayısı; sohbette mesajlar, gönderme, hazır yanıt, '
      'kendi mesajını silme', (tester) async {
    final env = await signedIn(tester);
    await tester.pumpWidget(
        env.wrap(const MeetupDetailScreen(meetupId: 'm_kahve'), overrides: overrides));
    await _settle(tester);
    expect(find.text('Chat · 2 new'), findsOneWidget, reason: 'demo verisinde iki mesaj');

    await tester.tap(find.byKey(const Key('meetup-chat')));
    await _settle(tester);
    expect(find.text('Kahve ☕ · Chat'), findsOneWidget);
    expect(find.text('Cam kenarındaki masayı tuttum ☕'), findsOneWidget);
    expect(find.text('Ayşe Yılmaz'), findsOneWidget);
    expect(find.text('Mehmet Kaya'), findsOneWidget);

    await tester.enterText(find.byKey(const Key('chat-input')), '  Ben de geliyorum  ');
    await tester.tap(find.byKey(const Key('chat-send')));
    await _settle(tester);
    var mine = (await env.db
            .collection('meetups/m_kahve/messages')
            .where('from', isEqualTo: 'u_demo')
            .get())
        .docs;
    expect(mine.single.data()['text'], 'Ben de geliyorum');
    expect(mine.single.data()['name'], 'Demo Kullanıcı');
    expect(find.text('Ben de geliyorum'), findsOneWidget);
    expect(tester.widget<TextField>(find.byKey(const Key('chat-input'))).controller!.text, isEmpty);

    await tester.tap(find.byKey(const Key('chat-quick-0')));
    await _settle(tester);
    expect(find.text('On my way 🚶'), findsWidgets);

    // Kendi mesajına uzun bas → sil.
    await tester.longPress(find.text('Ben de geliyorum'));
    await _settle(tester);
    await tester.tap(find.byKey(const Key('chat-delete-confirm')));
    await _settle(tester);
    expect(find.text('Ben de geliyorum'), findsNothing);
    mine = (await env.db
            .collection('meetups/m_kahve/messages')
            .where('from', isEqualTo: 'u_demo')
            .get())
        .docs;
    expect([for (final d in mine) d['text']], ['On my way 🚶']);

    // Geri dönünce okunmamış yok.
    await tester.pageBack();
    await _settle(tester);
    expect(find.text('Chat'), findsOneWidget);
    expect(env.prefs.getKeys().where((k) => k.startsWith('chatSeen.u_demo.')), hasLength(1));
  });

  testWidgets('başkasının mesajı şikâyet edilir (mesaj açıklamada); engellenenin mesajı '
      'görünmez', (tester) async {
    final env = await signedIn(tester);
    await tester.pumpWidget(
        env.wrap(const MeetupChatScreen(meetupId: 'm_kahve'), overrides: overrides));
    await _settle(tester);

    await tester.longPress(find.text('Yoldayım 🚶'));
    await _settle(tester);
    await tester.tap(find.byKey(const Key('report-spam')));
    await tester.pump();
    await tester.tap(find.byKey(const Key('report-also-block'))); // engelleme ayrıca aşağıda
    await tester.pump();
    await tester.tap(find.byKey(const Key('report-send')));
    await _settle(tester);
    final report = (await env.db.collection('reports').where('from', isEqualTo: 'u_demo').get())
        .docs
        .single
        .data();
    expect(report['target'], 'u_mehmet');
    expect(report['note'], '«Yoldayım 🚶»');

    await SafetyRepository(env.db).block('u_demo', 'u_mehmet');
    await _settle(tester);
    expect(find.text('Yoldayım 🚶'), findsNothing);
    expect(find.text('Cam kenarındaki masayı tuttum ☕'), findsOneWidget);
  });

  testWidgets('geri çeviren yazamaz; buluşma yoksa sohbet kapalı', (tester) async {
    final env = await signedIn(tester);
    await env.db.doc('meetups/m_kahve').update({'participants.u_demo': 'declined'});
    await tester.pumpWidget(
        env.wrap(const MeetupChatScreen(meetupId: 'm_kahve'), overrides: overrides));
    await _settle(tester);
    expect(find.byKey(const Key('chat-input')), findsNothing);
    expect(find.text("You declined this meetup, so you can't write here."), findsOneWidget);
    expect(find.text('Cam kenarındaki masayı tuttum ☕'), findsOneWidget, reason: 'okuyabilir');

    await env.db.doc('meetups/m_kahve').update({'active': false});
    await _settle(tester);
    expect(find.text('This meetup has ended, so the chat is closed.'), findsOneWidget);
  });

  testWidgets('konum kartı (D127): onayla gönderilir; gelen kartta uzaklık ve yol tarifi; '
      'hayalet modda ve konum yokken gönderilmez', (tester) async {
    final previousMap = MapLibrePlatform.createInstance;
    MapLibrePlatform.createInstance = FakeMapPlatform.new;
    addTearDown(() => MapLibrePlatform.createInstance = previousMap);
    final env = await signedIn(tester);
    Future<void> open(List<Override> extra) async {
      await tester.pumpWidget(const SizedBox());
      await tester.pumpWidget(env.wrap(
        const MeetupChatScreen(meetupId: 'm_kahve'),
        overrides: [...overrides, ...extra],
      ));
      await _settle(tester);
    }

    Future<List<Map<String, dynamic>>> mine() async => [
          for (final d in (await tester.runAsync(() => env.db
                  .collection('meetups/m_kahve/messages')
                  .where('from', isEqualTo: 'u_demo')
                  .get()))!
              .docs)
            d.data(),
        ];

    // Konum bilinmiyor.
    await open([locationTrackerProvider.overrideWith(_Unknown.new)]);
    await tester.tap(find.byKey(const Key('chat-location')));
    await _settle(tester, rounds: 3);
    expect(find.text("Your location isn't known yet."), findsOneWidget);
    expect(await mine(), isEmpty);

    // Hayalet mod.
    await env.prefs.setBool('ghost', true);
    await open([locationTrackerProvider.overrideWith(_AtHere.new)]);
    await tester.tap(find.byKey(const Key('chat-location')));
    await _settle(tester, rounds: 3);
    expect(find.text('Ghost mode is on: turn it off to send your location.'), findsOneWidget);
    expect(await mine(), isEmpty);
    await env.prefs.setBool('ghost', false);

    // Onaydan vazgeçince gitmez; onaylayınca konumla gider.
    await open([locationTrackerProvider.overrideWith(_AtHere.new)]);
    await tester.tap(find.byKey(const Key('chat-location')));
    await tester.pumpAndSettle();
    expect(find.textContaining('exact location to everyone in this meetup'), findsOneWidget);
    await tester.tap(find.text('Cancel'));
    await _settle(tester, rounds: 3);
    expect(await mine(), isEmpty);
    await tester.tap(find.byKey(const Key('chat-location')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('chat-location-confirm')));
    await _settle(tester);
    final sent = (await mine()).single;
    expect(sent['text'], '📍 My location');
    expect(sent['lat'], _here.lat);
    expect(sent['lng'], _here.lng);
    expect(find.text('📍 My location'), findsOneWidget);

    // Ayşe'nin konum kartı: uzaklık + yön, yol tarifi.
    final ayseAt = offsetMeters(_here, 0, 400);
    await tester.runAsync(() => env.db.doc('meetups/m_kahve/messages/loc1').set({
          'from': 'u_ayse',
          'name': 'Ayşe Yılmaz',
          'text': '📍 Konumum',
          'lat': ayseAt.lat,
          'lng': ayseAt.lng,
          'createdAt': Timestamp.now(),
        }));
    await _settle(tester);
    expect(find.text('400 m north'), findsOneWidget);
    expect(find.byKey(const Key('chat-loc-go-loc1')), findsOneWidget);
    expect(find.byKey(const Key('chat-loc-go-${'x'}')), findsNothing);
    await tester.tap(find.byKey(const Key('chat-loc-go-loc1')));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 400));
    expect(find.byType(NavigationScreen), findsOneWidget);
    final nav = tester.widget<NavigationScreen>(find.byType(NavigationScreen));
    expect(nav.place?.point, ayseAt);
    await tester.pumpWidget(const SizedBox());
    await _settle(tester, rounds: 3);
  });

  test('hesap silinince sohbet görülme kayıtları gider', () async {
    final env = await TestEnv.create();
    await env.prefs.setInt('chatSeen.u_demo.m1', 1);
    await env.prefs.setInt('chatSeen.u_other.m1', 1);
    await ChatSeen.forget(env.prefs, 'u_demo');
    expect(env.prefs.getKeys().where((k) => k.startsWith('chatSeen.')), ['chatSeen.u_other.m1']);
  });
}
