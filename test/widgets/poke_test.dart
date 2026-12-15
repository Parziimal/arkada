// D109: "Dürt" — arkadaşa hızlı tepki; alıcı uygulamayı açınca haritada görür.
import 'dart:async';

import 'package:arkada/core/location/location_source.dart';
import 'package:arkada/core/location/upload_policy.dart';
import 'package:arkada/data/models/poke.dart';
import 'package:arkada/data/repositories/poke_repository.dart';
import 'package:arkada/features/friends/friend_sheet.dart';
import 'package:arkada/features/map/home_map_screen.dart';
import 'package:arkada/state/providers.dart';
import 'package:cloud_firestore/cloud_firestore.dart' show Timestamp;
import 'package:material_ui/material_ui.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:maplibre_gl/maplibre_gl.dart' hide LocationSource;

import 'helpers.dart';
import 'fake_map_platform.dart';

/// Sunucu onayı gelmeyen (yavaş bağlantı) tepki gönderimi.
class _SlowPokes extends PokeRepository {
  _SlowPokes(super.db);

  final pending = Completer<void>();

  @override
  Future<void> send({required String from, required String to, required String emoji}) =>
      pending.future;
}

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

  testWidgets('arkadaş kartı: tepki gönderilir; 10 sn içinde ikincisi için "bekle"',
      (tester) async {
    final env = await signedIn(tester);
    final semantics = tester.ensureSemantics();
    await tester.pumpWidget(env.wrap(const Scaffold(body: FriendSheet(uid: 'u_ayse'))));
    await _settle(tester);

    // Beş tepki, her biri 48 dp'den büyük, adı okunur.
    for (var i = 0; i < Poke.emojis.length; i++) {
      final b = find.byKey(Key('poke-$i'));
      await tester.ensureVisible(b);
      expect(tester.getSize(b).width, greaterThanOrEqualTo(48));
    }
    expect(
      tester.getSemantics(find.byKey(const Key('poke-0'))),
      matchesSemantics(label: 'Send: Wave', isButton: true, hasTapAction: true,
          hasEnabledState: true, isEnabled: true),
    );

    await tester.tap(find.byKey(const Key('poke-0')));
    await _settle(tester);
    final doc = await env.db.doc('users/u_ayse/pokes/u_demo').get();
    expect(doc.data()!['emoji'], '👋');
    expect(doc.data()!['expireAt'], isA<Timestamp>(), reason: 'TTL alanı');
    expect(find.text('👋 sent ✓ Ayşe Yılmaz will see it in the app.'), findsOneWidget);

    // Hemen ikincisi: yazılmaz, kibarca bekletilir.
    await tester.tap(find.byKey(const Key('poke-1')));
    await _settle(tester);
    expect((await env.db.doc('users/u_ayse/pokes/u_demo').get()).data()!['emoji'], '👋');
    expect(find.text('You just sent one. Wait a few seconds.'), findsOneWidget);
    semantics.dispose();
  });

  testWidgets('haritada: gelen tepki bir kez gösterilir; yabancınınki gösterilmez',
      (tester) async {
    final env = await signedIn(tester);
    final previousMap = MapLibrePlatform.createInstance;
    MapLibrePlatform.createInstance = FakeMapPlatform.new;
    addTearDown(() => MapLibrePlatform.createInstance = previousMap);
    final pokes = PokeRepository(env.db);
    final haptics = <String>[];
    tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(SystemChannels.platform,
        (call) async {
      if (call.method == 'HapticFeedback.vibrate') haptics.add(call.arguments as String);
      return null;
    });
    addTearDown(() =>
        tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(SystemChannels.platform, null));

    // Uygulama kapalıyken gelen tepki: açılınca gösterilir.
    await pokes.send(from: 'u_can', to: 'u_demo', emoji: '🔥');
    Widget map() => env.wrap(
          const HomeMapScreen(),
          overrides: [locationSourceProvider.overrideWithValue(_QuietLocation())],
        );
    await tester.pumpWidget(map());
    await _settle(tester, rounds: 20);
    expect(find.byKey(const Key('poke-snack')), findsOneWidget);
    expect(find.text('🔥 Can Öztürk sent you a reaction'), findsOneWidget);
    expect(haptics, contains('HapticFeedbackType.lightImpact'));
    await tester.pump(const Duration(seconds: 5));
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('poke-snack')), findsNothing);

    // Açıkken gelen iki tepki tek bildirimde; arkadaş olmayanınki yok.
    await pokes.send(from: 'u_ayse', to: 'u_demo', emoji: '👋');
    await env.db.doc('users/u_demo/pokes/u_stranger').set({
      'emoji': '❤️',
      'createdAt': Timestamp.now(),
    });
    await pokes.send(from: 'u_zeynep', to: 'u_demo', emoji: '🤗');
    await _settle(tester);
    expect(find.byKey(const Key('poke-snack')), findsOneWidget);
    final text = tester.widget<Text>(find.descendant(
      of: find.byKey(const Key('poke-snack')),
      matching: find.byType(Text),
    )).data!;
    expect(text, startsWith('Reactions: '));
    expect(text, contains('👋 Ayşe Yılmaz'));
    expect(text, contains('🤗 Zeynep Demir'));
    expect(text, isNot(contains('❤️')));
    await tester.pump(const Duration(seconds: 5));
    await tester.pumpAndSettle();

    // Yeniden açılış: görülenler bir daha gösterilmez.
    await tester.pumpWidget(const SizedBox());
    await tester.pumpWidget(map());
    await _settle(tester, rounds: 20);
    expect(find.byKey(const Key('poke-snack')), findsNothing);
  });

  testWidgets('tepki gönderilirken kart kapanırsa hata yok, bekleme süresi kaydedilir',
      (tester) async {
    final env = await signedIn(tester);
    final pokes = _SlowPokes(env.db);
    final show = ValueNotifier(true);
    late WidgetRef ref;
    await tester.pumpWidget(env.wrap(
      Consumer(builder: (context, r, _) {
        ref = r;
        return ValueListenableBuilder<bool>(
          valueListenable: show,
          builder: (_, on, _) =>
              Scaffold(body: on ? const FriendSheet(uid: 'u_ayse') : const SizedBox()),
        );
      }),
      overrides: [pokeRepoProvider.overrideWithValue(pokes)],
    ));
    await _settle(tester);
    await tester.ensureVisible(find.byKey(const Key('poke-0')));
    await tester.tap(find.byKey(const Key('poke-0')));
    await tester.pump();

    show.value = false;
    await tester.pump();
    pokes.pending.complete();
    await tester.pump();
    expect(tester.takeException(), isNull);
    expect(ref.read(pokesSentProvider)['u_ayse'], isNotNull);
  });
}
