import 'package:arkada_takip/features/friends/friends_screen.dart';
import 'package:arkada_takip/features/safety/blocked_users_screen.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'helpers.dart';

void main() {
  testWidgets('arkadaşı engelle: onay → arkadaşlık silinir, engel listesinde görünür, kaldırılır',
      (tester) async {
    final env = await TestEnv.create();
    await env.auth.signInWithEmail('demo@arkada.app', 'demo1234');
    await tester.pumpWidget(env.wrap(const FriendsScreen()));
    await tester.pumpAndSettle();

    final menu = find.byKey(const Key('friend-menu-u_ayse'));
    await tester.ensureVisible(menu);
    await tester.tap(menu);
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('menu-block')));
    await tester.pumpAndSettle();
    expect(find.textContaining('Block Ayşe'), findsOneWidget);
    await tester.tap(find.byKey(const Key('confirm-block')));
    await tester.pumpAndSettle();

    expect((await env.db.doc('users/u_demo/blocked/u_ayse').get()).exists, isTrue);
    expect((await env.db.doc('users/u_demo/friends/u_ayse').get()).exists, isFalse);
    expect((await env.db.doc('users/u_ayse/friends/u_demo').get()).exists, isFalse);
    expect(find.byKey(const Key('friend-menu-u_ayse')), findsNothing);
    expect(find.textContaining('blocked.'), findsOneWidget);

    await tester.pumpWidget(env.wrap(const BlockedUsersScreen()));
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('unblock-u_ayse')), findsOneWidget);
    await tester.tap(find.byKey(const Key('unblock-u_ayse')));
    await tester.pumpAndSettle();
    expect((await env.db.doc('users/u_demo/blocked/u_ayse').get()).exists, isFalse);
    expect(find.text("You haven't blocked anyone."), findsOneWidget);
  });

  testWidgets('gelen isteği şikâyet et: neden seçilmeden gönderilmez; varsayılan olarak engeller',
      (tester) async {
    final env = await TestEnv.create();
    await env.auth.signInWithEmail('demo@arkada.app', 'demo1234');
    await tester.pumpWidget(env.wrap(const FriendsScreen()));
    await tester.pumpAndSettle();

    await tester.tap(find.byKey(const Key('request-menu-u_deniz')));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Report').last);
    await tester.pumpAndSettle();

    final send = find.byKey(const Key('report-send'));
    expect(tester.widget<FilledButton>(send).onPressed, isNull);
    await tester.tap(find.byKey(const Key('report-spam')));
    await tester.enterText(find.byKey(const Key('report-note')), 'Tanımıyorum');
    await tester.pumpAndSettle();
    await tester.tap(send);
    await tester.pumpAndSettle();

    final reports = await env.db.collection('reports').get();
    expect(reports.docs, hasLength(1));
    final r = reports.docs.single.data();
    expect(r['from'], 'u_demo');
    expect(r['target'], 'u_deniz');
    expect(r['reason'], 'spam');
    expect(r['note'], 'Tanımıyorum');
    // "Bu kişiyi de engelle" varsayılan açık: istek silindi, engellendi.
    expect((await env.db.doc('users/u_demo/blocked/u_deniz').get()).exists, isTrue);
    expect((await env.db.doc('friendRequests/u_deniz_u_demo').get()).exists, isFalse);
    expect(find.byKey(const Key('accept-u_deniz')), findsNothing);
    expect(find.textContaining('report was sent'), findsOneWidget);
  });
}
