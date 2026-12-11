import 'package:arkada_takip/core/location/location_source.dart';
import 'package:arkada_takip/core/location/upload_policy.dart';
import 'package:arkada_takip/data/models/invite.dart';
import 'package:arkada_takip/data/repositories/invite_repository.dart';
import 'package:arkada_takip/features/auth/sign_in_flow.dart';
import 'package:arkada_takip/features/friends/friends_screen.dart';
import 'package:arkada_takip/features/friends/invite_sheet.dart';
import 'package:arkada_takip/features/map/home_map_screen.dart';
import 'package:arkada_takip/state/providers.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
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

/// D63: davet bağlantısı ve QR kodu.
void main() {
  setUp(rootBundle.clear);

  testWidgets('davet bağlantım: QR ve bağlantı görünür, kopyalanır, yenilenince eskisi çalışmaz',
      (tester) async {
    tester.view.physicalSize = const Size(1080, 2400);
    tester.view.devicePixelRatio = 2.625;
    addTearDown(tester.view.reset);
    String? copied;
    tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(SystemChannels.platform, (call) async {
      if (call.method == 'Clipboard.setData') copied = (call.arguments as Map)['text'] as String?;
      return null;
    });
    addTearDown(() => tester.binding.defaultBinaryMessenger
        .setMockMethodCallHandler(SystemChannels.platform, null));

    final env = await TestEnv.create();
    await env.auth.signInWithEmail('demo@arkada.app', 'demo1234');
    await tester.pumpWidget(env.wrap(const Scaffold(body: AddFriendSheet())));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('invite-open')));
    for (var i = 0; i < 10; i++) {
      await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 20)));
      await tester.pump(const Duration(milliseconds: 100));
    }
    await tester.pumpAndSettle();

    expect(find.byKey(const Key('invite-qr')), findsOneWidget);
    final linkText = tester.widget<Text>(find.byKey(const Key('invite-link-text'))).data!;
    final code = InviteLink.codeFrom(Uri.parse(linkText));
    expect(linkText, startsWith('https://arkada-demo.web.app/i/'));
    expect(code, isNotNull);
    final doc = await env.db.doc('invites/$code').get();
    expect(doc.data()!['ownerUid'], 'u_demo');
    expect(doc.data()!['ownerName'], 'Demo Kullanıcı');
    expect(find.textContaining('Valid until'), findsOneWidget);

    await tester.tap(find.byKey(const Key('invite-copy')));
    await tester.pumpAndSettle();
    expect(copied, linkText);

    // "Yeni bağlantı": yeni kod, eskisi silinir (artık çalışmaz).
    await tester.ensureVisible(find.byKey(const Key('invite-renew')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('invite-renew')));
    await tester.pumpAndSettle();
    for (var i = 0; i < 5; i++) {
      await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 20)));
      await tester.pump(const Duration(milliseconds: 100));
    }
    final renewed = tester.widget<Text>(find.byKey(const Key('invite-link-text'))).data!;
    expect(renewed, isNot(linkText));
    expect((await env.db.doc('invites/$code').get()).exists, isFalse);
  });

  Future<(TestEnv, WidgetRef)> openHome(WidgetTester tester) async {
    tester.view.physicalSize = const Size(1080, 2400);
    tester.view.devicePixelRatio = 2.625;
    addTearDown(tester.view.reset);
    final previousMap = MapLibrePlatform.createInstance;
    MapLibrePlatform.createInstance = _NoMap.new;
    addTearDown(() => MapLibrePlatform.createInstance = previousMap);
    final env = await TestEnv.create();
    await env.auth.signInWithEmail('demo@arkada.app', 'demo1234');
    late WidgetRef ref;
    await tester.pumpWidget(env.wrap(
      Consumer(builder: (context, r, _) {
        ref = r;
        // Uygulamada AuthGate dinler; burada ana ekranla birlikte kurulur.
        r.watch(incomingLinkHandlerProvider);
        return const HomeMapScreen();
      }),
      overrides: [locationSourceProvider.overrideWithValue(_QuietLocation())],
    ));
    for (var i = 0; i < 20; i++) {
      await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 20)));
      await tester.pump(const Duration(milliseconds: 100));
    }
    return (env, ref);
  }

  testWidgets('açılan davet: sorulur, onaylanınca sahibine istek gider (arkadaş yapmaz)',
      (tester) async {
    final (env, _) = await openHome(tester);
    final burak = await InviteRepository(env.db).mine('u_burak', 'Burak Aydın');

    env.links.open('https://arkada-demo.web.app/i/${burak.code}');
    await tester.pumpAndSettle();
    expect(find.text('Burak Aydın is inviting you'), findsOneWidget);
    await tester.tap(find.byKey(const Key('invite-accept')));
    await tester.pumpAndSettle();

    final request = await env.db.doc('friendRequests/u_demo_u_burak').get();
    expect(request.data()!['to'], 'u_burak');
    expect(request.data()!['toName'], 'Burak Aydın');
    expect((await env.db.doc('users/u_demo/friends/u_burak').get()).exists, isFalse);
    expect(find.textContaining('Request sent'), findsOneWidget);
  });

  testWidgets('vazgeçince istek gitmez; geçersiz ve kendi bağlantım uyarı verir', (tester) async {
    final (env, _) = await openHome(tester);
    final burak = await InviteRepository(env.db).mine('u_burak', 'Burak Aydın');
    env.links.open('arkada://i/${burak.code}');
    await tester.pumpAndSettle();
    await tester.tap(find.text('Cancel'));
    await tester.pumpAndSettle();
    expect((await env.db.doc('friendRequests/u_demo_u_burak').get()).exists, isFalse);

    env.links.open('https://arkada-demo.web.app/i/Yok2345678');
    await tester.pumpAndSettle();
    expect(find.textContaining('invalid or has expired'), findsOneWidget);
    await tester.pump(const Duration(seconds: 5));
    await tester.pumpAndSettle();

    final mine = await InviteRepository(env.db).mine('u_demo', 'Demo Kullanıcı');
    env.links.open('https://arkada-demo.web.app/i/${mine.code}');
    await tester.pumpAndSettle();
    expect(find.textContaining('your own invite link'), findsOneWidget);
  });

  testWidgets('oturum yüklenirken açılan davet sayfası bekler, hata göstermez (D66)', (tester) async {
    tester.view.physicalSize = const Size(1080, 2400);
    tester.view.devicePixelRatio = 2.625;
    addTearDown(tester.view.reset);
    final env = await TestEnv.create();
    await env.auth.signInWithEmail('demo@arkada.app', 'demo1234');
    // İlk karede oturum bilgisi daha gelmemiş: profil boş görünür.
    await tester.pumpWidget(env.wrap(const Scaffold(body: InviteSheet())));
    for (var i = 0; i < 10; i++) {
      await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 20)));
      await tester.pump(const Duration(milliseconds: 100));
    }
    expect(find.byKey(const Key('invite-error')), findsNothing);
    expect(find.byKey(const Key('invite-qr')), findsOneWidget);
  });

  testWidgets('uygulama davet bağlantısıyla açılınca da sorulur (soğuk açılış, D66)', (tester) async {
    tester.view.physicalSize = const Size(1080, 2400);
    tester.view.devicePixelRatio = 2.625;
    addTearDown(tester.view.reset);
    final previousMap = MapLibrePlatform.createInstance;
    MapLibrePlatform.createInstance = _NoMap.new;
    addTearDown(() => MapLibrePlatform.createInstance = previousMap);
    final env = await TestEnv.create();
    final burak = await InviteRepository(env.db).mine('u_burak', 'Burak Aydın');
    env.links.initialLink = Uri.parse('https://arkada-demo.web.app/i/${burak.code}');
    await env.auth.signInWithEmail('demo@arkada.app', 'demo1234');
    await tester.pumpWidget(env.wrap(
      Consumer(builder: (context, r, _) {
        r.watch(incomingLinkHandlerProvider);
        return const HomeMapScreen();
      }),
      overrides: [locationSourceProvider.overrideWithValue(_QuietLocation())],
    ));
    for (var i = 0; i < 20; i++) {
      await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 20)));
      await tester.pump(const Duration(milliseconds: 100));
    }
    expect(find.text('Burak Aydın is inviting you'), findsOneWidget);
  });

  testWidgets('zaten arkadaş olunan kişinin bağlantısı istek göndermez', (tester) async {
    final (env, _) = await openHome(tester);
    final ayse = await InviteRepository(env.db).mine('u_ayse', 'Ayşe');
    env.links.open('https://arkada-demo.web.app/i/${ayse.code}');
    await tester.pumpAndSettle();
    expect(find.text('You are already friends.'), findsOneWidget);
    expect(find.byKey(const Key('invite-accept')), findsNothing);
  });
}
