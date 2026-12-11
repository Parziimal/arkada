import 'package:arkada_takip/core/location/location_source.dart';
import 'package:arkada_takip/core/location/upload_policy.dart';
import 'package:arkada_takip/data/models/user_status.dart';
import 'package:arkada_takip/data/repositories/status_repository.dart';
import 'package:arkada_takip/features/friends/friend_sheet.dart';
import 'package:arkada_takip/features/map/home_map_screen.dart';
import 'package:arkada_takip/state/providers.dart';
import 'package:cloud_firestore/cloud_firestore.dart' show Timestamp;
import 'package:flutter/foundation.dart';
import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:maplibre_gl/maplibre_gl.dart' hide LocationSource;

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

class _NoMap extends MapLibreMethodChannel {
  @override
  Widget buildView(
    Map<String, dynamic> creationParams,
    OnPlatformViewCreatedCallback onPlatformViewCreated,
    Set<Factory<OneSequenceGestureRecognizer>>? gestureRecognizers,
  ) =>
      const ColoredBox(color: Color(0xFFEDE7F6));

  @override
  // ignore: must_call_super
  void dispose() {}
}

Future<void> _settle(WidgetTester tester, {int rounds = 10}) async {
  for (var i = 0; i < rounds; i++) {
    await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 20)));
    await tester.pump(const Duration(milliseconds: 100));
  }
}

Future<UserStatus> _statusOf(TestEnv env, String uid) async =>
    UserStatus.fromMap(uid, (await env.db.doc('statuses/$uid').get()).data()!);

/// D65: "🙋 Müsaitim" diyen arkadaşa "Geliyorum 👋".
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

  testWidgets('arkadaş kartı: "Geliyorum" gönderilir, geri alınır; başka durumda düğme yok',
      (tester) async {
    final env = await signedIn(tester);
    await tester.pumpWidget(env.wrap(const Scaffold(body: FriendSheet(uid: 'u_mehmet'))));
    await _settle(tester);

    await tester.tap(find.byKey(const Key('reply-coming')));
    await _settle(tester);
    final reply = await env.db.doc('statuses/u_mehmet/replies/u_demo').get();
    expect(reply.exists, isTrue);
    expect((reply.data()!['statusAt'] as Timestamp).toDate(),
        (await _statusOf(env, 'u_mehmet')).updatedAt);
    expect(find.text('Sent ✓ Mehmet Kaya will see it in the app.'), findsOneWidget);
    expect(find.byKey(const Key('reply-coming')), findsNothing);

    await tester.tap(find.byKey(const Key('reply-cancel')));
    await _settle(tester);
    expect((await env.db.doc('statuses/u_mehmet/replies/u_demo').get()).exists, isFalse);
    expect(find.byKey(const Key('reply-coming')), findsOneWidget);

    // Mehmet yeni bir "Müsaitim" koyarsa eski yanıt ona sayılmaz.
    await tester.tap(find.byKey(const Key('reply-coming')));
    await _settle(tester);
    await StatusRepository(env.db)
        .set('u_mehmet', emoji: '🙋', preset: StatusPreset.available, hours: 3);
    await _settle(tester);
    expect(find.byKey(const Key('reply-coming')), findsOneWidget);

    await tester.pumpWidget(env.wrap(const Scaffold(body: FriendSheet(uid: 'u_zeynep'))));
    await _settle(tester);
    expect(find.textContaining('Reading'), findsOneWidget);
    expect(find.byKey(const Key('reply-coming')), findsNothing);
  });

  testWidgets('durumum: gelenler şeritte adlarıyla, yenisi gelince kısa bildirim', (tester) async {
    final env = await signedIn(tester);
    final previousMap = MapLibrePlatform.createInstance;
    MapLibrePlatform.createInstance = _NoMap.new;
    addTearDown(() => MapLibrePlatform.createInstance = previousMap);
    final statuses = StatusRepository(env.db);
    await statuses.set('u_demo', emoji: '🙋', preset: StatusPreset.available, hours: 1);
    final mine = await _statusOf(env, 'u_demo');

    await tester.pumpWidget(env.wrap(
      const HomeMapScreen(),
      overrides: [locationSourceProvider.overrideWithValue(_QuietLocation())],
    ));
    await _settle(tester, rounds: 20);
    expect(find.byKey(const Key('my-status-pill')), findsOneWidget);
    expect(find.byKey(const Key('coming-line')), findsNothing);

    await statuses.reply('u_demo', 'u_ayse', mine);
    await _settle(tester);
    expect(find.text('👋 Ayşe Yılmaz is coming'), findsNWidgets(2), reason: 'şerit + bildirim');
    await tester.pump(const Duration(seconds: 5));
    await tester.pumpAndSettle();

    await statuses.reply('u_demo', 'u_can', mine);
    // Arkadaşım olmayanın ve eski bir duruma verilmiş yanıt sayılmaz.
    await statuses.reply('u_demo', 'u_deniz', mine);
    await env.db.doc('statuses/u_demo/replies/u_mehmet').set({
      'kind': 'coming',
      'statusAt': Timestamp.fromDate(mine.updatedAt.subtract(const Duration(hours: 1))),
      'createdAt': Timestamp.now(),
    });
    await _settle(tester);
    expect(find.text('👋 Ayşe Yılmaz and Can Öztürk are coming'), findsOneWidget);
    expect(find.text('👋 Can Öztürk is coming'), findsOneWidget, reason: 'yalnız yeni gelen');
    await tester.pump(const Duration(seconds: 5));
    await tester.pumpAndSettle();

    // Durum bitince ya da kalkınca satır da gider.
    await statuses.clear('u_demo');
    await _settle(tester);
    expect(find.byKey(const Key('coming-line')), findsNothing);
    expect((await env.db.doc('statuses/u_demo/replies/u_ayse').get()).exists, isFalse);
  });
}
