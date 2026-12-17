// D142: çevrimdışıyken Firestore yazımı sunucu onayını bağlantı gelene dek
// beklemez; pencereler dönen çarkta kalmaz, yazım kuyrukta gönderilir.
import 'dart:async';

import 'package:arkada/core/geo/geo.dart';
import 'package:arkada/data/models/friendship.dart';
import 'package:arkada/data/repositories/friend_repository.dart';
import 'package:arkada/data/repositories/meetup_repository.dart';
import 'package:arkada/data/repositories/poke_repository.dart';
import 'package:arkada/data/repositories/status_repository.dart';
import 'package:arkada/data/models/user_status.dart';
import 'package:arkada/features/friends/friend_sheet.dart';
import 'package:arkada/features/friends/friends_screen.dart';
import 'package:arkada/features/meetups/create_meetup_sheet.dart';
import 'package:arkada/data/models/friend_circle.dart';
import 'package:arkada/state/circles.dart';
import 'package:arkada/features/status/status_sheet.dart';
import 'package:arkada/state/providers.dart';
import 'package:cloud_firestore/cloud_firestore.dart' show FirebaseException;
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import 'helpers.dart';

class _OfflineMeetups extends MeetupRepository {
  _OfflineMeetups(super.db);

  int created = 0;

  @override
  Future<String> create({
    required String ownerId,
    required String ownerName,
    required String title,
    required GeoPoint point,
    required List<String> inviteeUids,
    required Duration duration,
    bool race = false,
    DateTime? startsAt,
  }) {
    created++;
    return Completer<String>().future;
  }
}

class _OfflinePokes extends PokeRepository {
  _OfflinePokes(super.db);

  @override
  Future<void> send({required String from, required String to, required String emoji}) =>
      Completer<void>().future;
}

class _OfflineStatus extends StatusRepository {
  _OfflineStatus(super.db);

  @override
  Future<void> set(
    String uid, {
    required String emoji,
    StatusPreset? preset,
    String text = '',
    required int hours,
  }) =>
      Completer<void>().future;
}

/// Çevrimdışı: durum görünürlüğü yazımları hiç onaylanmıyor; çağrılar kaydedilir.
class _OfflineAudience extends FriendRepository {
  _OfflineAudience(super.db);

  final calls = <String, bool>{};

  @override
  Future<void> setStatusVisible(String me, String friend, bool visible) {
    calls[friend] = visible;
    return Completer<void>().future;
  }
}

/// Sunucu kabulü reddediyor (ör. istek o arada geri çekildi).
class _RejectingFriends extends FriendRepository {
  _RejectingFriends(super.db);

  @override
  Future<void> accept(FriendRequest request) async =>
      throw FirebaseException(plugin: 'cloud_firestore', code: 'permission-denied');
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

  testWidgets('buluşma oluşturma: onay gelmese de pencere kapanır', (tester) async {
    final env = await signedIn(tester);
    final meetups = _OfflineMeetups(env.db);
    await tester.pumpWidget(env.wrap(
      Builder(
        builder: (context) => Scaffold(
          body: Center(
            child: TextButton(
              onPressed: () => Navigator.of(context).push(MaterialPageRoute<void>(
                builder: (_) => const Scaffold(
                  body: CreateMeetupSheet(point: GeoPoint(40.99, 29.03)),
                ),
              )),
              child: const Text('aç'),
            ),
          ),
        ),
      ),
      overrides: [meetupRepoProvider.overrideWithValue(meetups)],
    ));
    await tester.tap(find.text('aç'));
    await _settle(tester);
    await tester.tap(find.byKey(const Key('invite-u_ayse')));
    await tester.ensureVisible(find.byKey(const Key('create-meetup')));
    await tester.tap(find.byKey(const Key('create-meetup')));
    await tester.pump();
    expect(meetups.created, 1);
    expect(find.byType(CreateMeetupSheet), findsOneWidget, reason: 'önce kısa bekler');

    await tester.pump(const Duration(seconds: 5));
    await tester.pumpAndSettle();
    expect(find.byType(CreateMeetupSheet), findsNothing);
    expect(find.text('Meetup created, invitations sent.'), findsOneWidget);
  });

  testWidgets('dürt: onay gelmese de "gönderildi" denir ve bekleme süresi başlar',
      (tester) async {
    final env = await signedIn(tester);
    await tester.pumpWidget(env.wrap(
      const Scaffold(body: FriendSheet(uid: 'u_ayse')),
      overrides: [pokeRepoProvider.overrideWithValue(_OfflinePokes(env.db))],
    ));
    await _settle(tester);
    await tester.ensureVisible(find.byKey(const Key('poke-0')));
    await tester.tap(find.byKey(const Key('poke-0')));
    await tester.pump(const Duration(seconds: 5));
    expect(find.textContaining('👋 sent'), findsOneWidget);

    await tester.tap(find.byKey(const Key('poke-0')));
    await tester.pump();
    expect(find.textContaining('Wait a few seconds'), findsOneWidget);
  });

  testWidgets('istek kabulü reddedilirse kısa bildirim (D143)', (tester) async {
    final env = await TestEnv.create();
    await env.auth.signInWithEmail('demo@arkada.app', 'demo1234');
    await tester.pumpWidget(env.wrap(
      const FriendsScreen(),
      overrides: [friendRepoProvider.overrideWithValue(_RejectingFriends(env.db))],
    ));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('accept-u_deniz')));
    await tester.pumpAndSettle();
    expect(find.text("Couldn't do that. Check your connection and try again."), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('durum: kaydedilirken pencere elle kapatılırsa alttaki ekran kapanmaz',
      (tester) async {
    final env = await signedIn(tester);
    await tester.pumpWidget(env.wrap(
      Builder(
        builder: (context) => Scaffold(
          body: Center(
            child: TextButton(
              key: const Key('host-open'),
              onPressed: () => showModalBottomSheet<void>(
                context: context,
                isScrollControlled: true,
                builder: (_) => const StatusSheet(),
              ),
              child: const Text('ana ekran'),
            ),
          ),
        ),
      ),
      overrides: [statusRepoProvider.overrideWithValue(_OfflineStatus(env.db))],
    ));
    await tester.tap(find.byKey(const Key('host-open')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('status-preset-studying')));
    await tester.pump();
    await tester.tap(find.byKey(const Key('status-share')));
    await tester.pump();

    // Kullanıcı beklemeden geri tuşuyla kapatır.
    await tester.binding.handlePopRoute();
    await tester.pumpAndSettle();
    expect(find.byType(StatusSheet), findsNothing);
    await tester.pump(const Duration(seconds: 5));
    await tester.pumpAndSettle();
    expect(find.text('ana ekran'), findsOneWidget);
  });

  testWidgets('çember seçimi: çevrimdışıyken de bütün arkadaşların yazımı hemen başlar',
      (tester) async {
    final env = await signedIn(tester);
    await env.prefs.setString(
      MyCircles.keyFor('u_demo'),
      encodeCircles(const [
        FriendCircle(id: 'c1', name: 'Aile', emoji: '👪', members: {'u_ayse', 'u_mehmet'}),
      ]),
    );
    final friends = _OfflineAudience(env.db);
    await tester.pumpWidget(env.wrap(
      const Scaffold(body: StatusSheet()),
      overrides: [friendRepoProvider.overrideWithValue(friends)],
    ));
    await tester.pumpAndSettle();
    await tester.ensureVisible(find.byKey(const Key('status-audience')));
    await tester.tap(find.byKey(const Key('status-audience')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('audience-circle-c1')));
    await tester.pump();
    expect(friends.calls, {
      'u_zeynep': false,
      'u_can': false,
      'u_elif': false,
      'u_selin': false,
    });
  });
}
