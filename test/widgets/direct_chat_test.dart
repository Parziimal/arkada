// D130: iki arkadaşın birebir sohbeti.
import 'dart:async';

import 'package:arkada/core/geo/geo.dart';
import 'package:arkada/core/location/location_source.dart';
import 'package:arkada/core/location/upload_policy.dart';
import 'package:arkada/data/models/chat_message.dart';
import 'package:arkada/data/repositories/direct_chat_repository.dart';
import 'package:arkada/features/chat/direct_chat_screen.dart';
import 'package:arkada/features/friends/friends_screen.dart';
import 'package:arkada/state/location_tracker.dart';
import 'package:arkada/state/providers.dart';
import 'package:cloud_firestore/cloud_firestore.dart' show Timestamp;
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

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

/// Çevrimdışı: yazım sunucu onayını hiç almıyor (D142).
class _OfflineChat extends DirectChatRepository {
  _OfflineChat(super.db);

  final sent = <String>[];

  @override
  Future<void> send({
    required String me,
    required String peer,
    required String name,
    required String text,
    GeoPoint? at,
  }) {
    sent.add(text);
    return Completer<void>().future;
  }
}

Future<void> _settle(WidgetTester tester, {int rounds = 10}) async {
  for (var i = 0; i < rounds; i++) {
    await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 20)));
    await tester.pump(const Duration(milliseconds: 100));
  }
}

const _chat = 'chats/u_ayse~u_demo/messages';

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

  /// Ayşe yazıyor: mesaj ve iki tarafın dizini (uygulamadaki toplu yazım gibi).
  Future<void> ayseWrites(TestEnv env, String text) async {
    await env.db.collection(_chat).add({
      ...ChatMessage.directDraft(from: 'u_ayse', to: 'u_demo', name: 'Ayşe Yılmaz', text: text),
      'createdAt': Timestamp.now(),
    });
    final thread = {'at': Timestamp.now(), 'from': 'u_ayse'};
    await env.db.doc('users/u_demo/threads/u_ayse').set(thread);
    await env.db.doc('users/u_ayse/threads/u_demo').set(thread);
  }

  testWidgets('arkadaş listesinde "yeni mesaj"; karttan sohbete; gönderme iki tarafın '
      'dizinini günceller; açınca okundu; kendi mesajını silme', (tester) async {
    final env = await signedIn(tester);
    await tester.pumpWidget(env.wrap(const FriendsScreen(), overrides: overrides));
    await _settle(tester);
    expect(find.byKey(const Key('friend-unread-u_ayse')), findsNothing,
        reason: 'demo sohbetinde son mesaj benden');

    await ayseWrites(env, 'Neredesin?');
    await _settle(tester);
    expect(find.byKey(const Key('friend-unread-u_ayse')), findsOneWidget);
    expect(find.text('💬 New message'), findsOneWidget);

    await tester.tap(find.byKey(const Key('friend-where-u_ayse')));
    await _settle(tester);
    expect(find.text('Message · new'), findsOneWidget);
    await tester.tap(find.byKey(const Key('friend-chat')));
    await _settle(tester);
    expect(find.byType(DirectChatScreen), findsOneWidget);
    expect(find.text('Bu akşam kahveye geliyor musun? ☕'), findsOneWidget, reason: 'demo verisi');
    expect(find.text('Neredesin?'), findsOneWidget);

    await tester.enterText(find.byKey(const Key('chat-input')), '  Yoldayım, 10 dk  ');
    await tester.tap(find.byKey(const Key('chat-send')));
    await _settle(tester);
    final mine = (await env.db.collection(_chat).where('from', isEqualTo: 'u_demo').get())
        .docs
        .map((d) => d.data())
        .where((d) => d['text'] == 'Yoldayım, 10 dk')
        .single;
    expect(mine['to'], 'u_ayse');
    expect(mine['name'], 'Demo Kullanıcı');
    expect(mine['expireAt'], isA<Timestamp>());
    for (final path in ['users/u_ayse/threads/u_demo', 'users/u_demo/threads/u_ayse']) {
      expect((await env.db.doc(path).get()).data()!['from'], 'u_demo', reason: path);
    }
    expect(find.text('Yoldayım, 10 dk'), findsOneWidget);
    expect(tester.widget<TextField>(find.byKey(const Key('chat-input'))).controller!.text, isEmpty);

    // Birebir sohbetin hazır yanıtları: önce "Neredesin?".
    await tester.tap(find.byKey(const Key('chat-quick-0')));
    await _settle(tester);
    expect(find.text('Where are you? 👀'), findsWidgets);

    // Kendi mesajına uzun bas → sil.
    await tester.longPress(find.text('Yoldayım, 10 dk'));
    await _settle(tester);
    await tester.tap(find.byKey(const Key('chat-delete-confirm')));
    await _settle(tester);
    expect(find.text('Yoldayım, 10 dk'), findsNothing);

    // Geri dönünce "yeni mesaj" yok; okundu bilgisi telefonda.
    await tester.pageBack();
    await _settle(tester);
    expect(find.byKey(const Key('friend-unread-u_ayse')), findsNothing);
    expect(env.prefs.getKeys(), contains('chatSeen.u_demo.dm~u_ayse'));
  });

  testWidgets('arkadaşlık bitince yazılamaz; karşı tarafın mesajı şikâyet edilir',
      (tester) async {
    final env = await signedIn(tester);
    await tester.pumpWidget(
        env.wrap(const DirectChatScreen(peer: 'u_ayse'), overrides: overrides));
    await _settle(tester);
    expect(find.text('Ayşe Yılmaz'), findsWidgets, reason: 'başlıkta adı');
    expect(find.byKey(const Key('chat-input')), findsOneWidget);

    await tester.longPress(find.text('Bu akşam kahveye geliyor musun? ☕'));
    await _settle(tester);
    await tester.tap(find.byKey(const Key('report-spam')));
    await tester.pump();
    await tester.tap(find.byKey(const Key('report-send')));
    await _settle(tester);
    final report = (await env.db.collection('reports').where('from', isEqualTo: 'u_demo').get())
        .docs
        .single
        .data();
    expect(report['target'], 'u_ayse');
    expect(report['note'], '«Bu akşam kahveye geliyor musun? ☕»');

    await env.db.doc('users/u_demo/friends/u_ayse').delete();
    await _settle(tester);
    expect(find.byKey(const Key('chat-input')), findsNothing);
    expect(find.text("You're no longer friends, so you can't write here."), findsOneWidget);
  });

  testWidgets('konum kartı: onayda kişinin adı; onaylayınca enlem ve boylamla gider',
      (tester) async {
    final env = await signedIn(tester);
    await tester.pumpWidget(env.wrap(
      const DirectChatScreen(peer: 'u_ayse'),
      overrides: [...overrides, locationTrackerProvider.overrideWith(_AtHere.new)],
    ));
    await _settle(tester);
    await tester.tap(find.byKey(const Key('chat-location')));
    await _settle(tester, rounds: 3);
    expect(find.text("Send your exact location to Ayşe Yılmaz? It's deleted after 7 days."),
        findsOneWidget);
    await tester.tap(find.byKey(const Key('chat-location-confirm')));
    await _settle(tester);
    final card = (await tester.runAsync(
            () => env.db.collection(_chat).where('from', isEqualTo: 'u_demo').get()))!
        .docs
        .map((d) => d.data())
        .where((d) => d.containsKey('lat'))
        .single;
    expect((card['lat'], card['lng']), (_here.lat, _here.lng));
    expect(card['text'], '📍 My location');
  });

  test('ana ekran rozeti: okunmamış mesajı olan arkadaş sayısı', () async {
    final env = await TestEnv.create();
    await env.auth.signInWithEmail('demo@arkada.app', 'demo1234');
    final c = ProviderContainer(overrides: [
      backendProvider.overrideWithValue(env.backend),
      sharedPrefsProvider.overrideWithValue(env.prefs),
    ]);
    addTearDown(c.dispose);
    final sub = c.listen(directUnreadCountProvider, (_, _) {});
    addTearDown(sub.close);
    Future<void> settle() async {
      for (var i = 0; i < 5; i++) {
        await Future<void>.delayed(const Duration(milliseconds: 20));
      }
    }

    await settle();
    expect(c.read(directUnreadCountProvider), 0);
    await ayseWrites(env, 'Selam');
    await settle();
    expect(c.read(directUnreadCountProvider), 1);
    expect(c.read(directUnreadProvider('u_ayse')), isTrue);
    c.read(chatSeenProvider.notifier).markSeen(directSeenKey('u_ayse'), DateTime.now());
    await settle();
    expect(c.read(directUnreadCountProvider), 0);
  });

  testWidgets('çevrimdışı: mesaj kuyrukta beklerken yazma kutusu kilitli kalmaz (D142)',
      (tester) async {
    final env = await signedIn(tester);
    final chat = _OfflineChat(env.db);
    await tester.pumpWidget(env.wrap(
      const DirectChatScreen(peer: 'u_ayse'),
      overrides: [...overrides, directChatRepoProvider.overrideWithValue(chat)],
    ));
    await _settle(tester);
    await tester.enterText(find.byKey(const Key('chat-input')), 'yoldayım');
    await tester.tap(find.byKey(const Key('chat-send')));
    await tester.pump();
    expect(chat.sent, ['yoldayım']);

    await tester.pump(const Duration(seconds: 5));
    final send = tester.widget<IconButton>(find.byKey(const Key('chat-send')));
    expect(send.onPressed, isNotNull, reason: 'kutu yeniden kullanılabilir');
    expect(find.text('yoldayım'), findsNothing, reason: 'kutu temizlendi');

    await tester.enterText(find.byKey(const Key('chat-input')), 'geliyorum');
    await tester.tap(find.byKey(const Key('chat-send')));
    await tester.pump();
    expect(chat.sent, ['yoldayım', 'geliyorum']);
    await tester.pump(const Duration(seconds: 5));
  });
}

