import 'package:arkada_takip/core/location/location_source.dart';
import 'package:arkada_takip/core/location/upload_policy.dart';
import 'package:arkada_takip/features/friends/friends_screen.dart';
import 'package:arkada_takip/features/map/home_map_screen.dart';
import 'package:arkada_takip/state/location_tracker.dart';
import 'package:arkada_takip/state/providers.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_riverpod/misc.dart' show Override;
import 'package:flutter_test/flutter_test.dart';
import 'package:maplibre_gl/maplibre_gl.dart' hide LocationSource;

import 'helpers.dart';

class _Location implements LocationSource {
  _Location(this.access);

  LocationAccess access;
  int appSettingsOpened = 0;
  int locationSettingsOpened = 0;

  @override
  Future<LocationAccess> checkAccess() async => access;
  @override
  Future<LocationAccess> requestAccess({bool background = false}) async => access;
  @override
  Future<void> openSettings() async => appSettingsOpened++;
  @override
  Future<void> openLocationSettings() async => locationSettingsOpened++;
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

Future<void> _setLifecycle(AppLifecycleState state) =>
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger.handlePlatformMessage(
      'flutter/lifecycle',
      const StringCodec().encodeMessage(state.toString()),
      (_) {},
    );

Future<void> _settle(WidgetTester tester, {int rounds = 20}) async {
  for (var i = 0; i < rounds; i++) {
    await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 20)));
    await tester.pump(const Duration(milliseconds: 100));
  }
}

/// D64: boş ve hata durumları ne olduğunu söyler ve çıkış yolunu tek dokunuşa
/// koyar.
void main() {
  setUp(rootBundle.clear);

  Future<(TestEnv, WidgetRef)> openHome(
    WidgetTester tester, {
    required LocationSource location,
    bool noFriends = false,
    List<Override> overrides = const [],
  }) async {
    tester.view.physicalSize = const Size(1080, 2400);
    tester.view.devicePixelRatio = 2.625;
    addTearDown(tester.view.reset);
    final previousMap = MapLibrePlatform.createInstance;
    MapLibrePlatform.createInstance = _NoMap.new;
    addTearDown(() => MapLibrePlatform.createInstance = previousMap);
    final env = await TestEnv.create();
    // İlk açılıştaki "her zaman" izni açıklaması bu testlerin konusu değil.
    await env.prefs.setBool('onboardingDone', true);
    if (noFriends) {
      for (final d in (await env.db.collection('users/u_demo/friends').get()).docs) {
        await d.reference.delete();
      }
    }
    await env.auth.signInWithEmail('demo@arkada.app', 'demo1234');
    late WidgetRef ref;
    await tester.pumpWidget(env.wrap(
      Consumer(builder: (context, r, _) {
        ref = r;
        return const HomeMapScreen();
      }),
      overrides: [locationSourceProvider.overrideWithValue(location), ...overrides],
    ));
    await _settle(tester);
    return (env, ref);
  }

  testWidgets('arkadaşı olmayan: haritada davet şeridi davet sayfasını açar', (tester) async {
    await openHome(tester, location: _Location(LocationAccess.whileInUse), noFriends: true);
    expect(find.byKey(const Key('pill-no-friends')), findsOneWidget);
    expect(find.textContaining('No friends yet'), findsOneWidget);
    expect(find.byKey(const Key('pill-location-off')), findsNothing);
    expect(find.byKey(const Key('pill-offline')), findsNothing);
    // Dokunma hedefi en az 48 dp (D57).
    expect(tester.getSize(find.byKey(const Key('pill-no-friends'))).height, greaterThanOrEqualTo(48 + 8));

    await tester.tap(find.byKey(const Key('pill-no-friends')));
    await _settle(tester, rounds: 10);
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('invite-qr')), findsOneWidget);
  });

  testWidgets('arkadaşı olanda davet şeridi yok', (tester) async {
    await openHome(tester, location: _Location(LocationAccess.whileInUse));
    expect(find.byKey(const Key('pill-no-friends')), findsNothing);
  });

  testWidgets('konum izni kapalı: şerit görünür; ayarlardan açıp dönünce kaybolur, paylaşım başlar',
      (tester) async {
    final location = _Location(LocationAccess.deniedForever);
    final (_, ref) = await openHome(tester, location: location);
    expect(find.byKey(const Key('pill-location-off')), findsOneWidget);
    expect(find.textContaining('Location permission is off'), findsOneWidget);
    expect(ref.read(locationTrackerProvider).tracking, isFalse);

    // Kalıcı retteyse şerit uygulamanın ayarlarını doğrudan açar.
    await tester.pump(const Duration(seconds: 5));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('pill-location-off')));
    await tester.pump();
    expect(location.appSettingsOpened, 1);
    expect(location.locationSettingsOpened, 0);

    // Kullanıcı ayarlardan izni verip geri döner.
    location.access = LocationAccess.whileInUse;
    for (final s in [
      AppLifecycleState.inactive,
      AppLifecycleState.hidden,
      AppLifecycleState.paused,
      AppLifecycleState.hidden,
      AppLifecycleState.inactive,
      AppLifecycleState.resumed,
    ]) {
      await _setLifecycle(s);
    }
    await _settle(tester, rounds: 5);
    expect(find.byKey(const Key('pill-location-off')), findsNothing);
    expect(ref.read(locationTrackerProvider).tracking, isTrue);
    await tester.pump(const Duration(seconds: 5));
  });

  testWidgets('telefonun konumu kapalı: ayrı metin, telefonun konum ayarlarını açar', (tester) async {
    final location = _Location(LocationAccess.serviceDisabled);
    await openHome(tester, location: location);
    expect(find.textContaining("Your phone's location is off"), findsOneWidget);
    // Açılıştaki bildirim de şerit de telefonun konum ayarlarını açar
    // (uygulama ayarlarında konum servisi açılamaz).
    await tester.tap(find.widgetWithText(SnackBarAction, 'Settings'));
    await tester.pump();
    expect(location.locationSettingsOpened, 1);
    await tester.pump(const Duration(seconds: 5));
    await tester.pumpAndSettle();

    await tester.tap(find.byKey(const Key('pill-location-off')));
    await tester.pump();
    expect(location.locationSettingsOpened, 2);
    expect(location.appSettingsOpened, 0);
    await tester.pump(const Duration(seconds: 5));
  });

  testWidgets('bağlantı yoksa çevrimdışı şeridi görünür', (tester) async {
    await openHome(
      tester,
      location: _Location(LocationAccess.whileInUse),
      overrides: [onlineProvider.overrideWith((ref) => Stream.value(false))],
    );
    expect(find.byKey(const Key('pill-offline')), findsOneWidget);
    expect(find.textContaining('Offline'), findsOneWidget);
  });

  testWidgets('arkadaş listesi boşken iki yol: davet ve e-posta/telefonla arama', (tester) async {
    tester.view.physicalSize = const Size(1080, 2400);
    tester.view.devicePixelRatio = 2.625;
    addTearDown(tester.view.reset);
    final env = await TestEnv.create();
    for (final d in (await env.db.collection('users/u_demo/friends').get()).docs) {
      await d.reference.delete();
    }
    await env.auth.signInWithEmail('demo@arkada.app', 'demo1234');
    await tester.pumpWidget(env.wrap(const FriendsScreen()));
    await _settle(tester, rounds: 10);
    expect(find.byKey(const Key('friends-empty')), findsOneWidget);

    await tester.tap(find.byKey(const Key('friends-empty-search')));
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('invite-open')), findsOneWidget, reason: 'arkadaş ekleme sayfası');
    await tester.tapAt(const Offset(10, 10));
    await tester.pumpAndSettle();

    await tester.tap(find.byKey(const Key('friends-empty-invite')));
    await _settle(tester, rounds: 10);
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('invite-qr')), findsOneWidget);
  });
}
