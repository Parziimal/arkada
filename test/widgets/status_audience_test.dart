import 'package:arkada/data/models/friend_circle.dart';
import 'package:arkada/features/status/status_sheet.dart';
import 'package:arkada/state/circles.dart';
import 'package:arkada/state/providers.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import 'helpers.dart';

/// "Durumumu kimler görsün" (D136).
void main() {
  Future<Map<String, bool>> hidden(TestEnv env) async {
    final q = await env.db.collection('users/u_demo/friends').get();
    return {for (final d in q.docs) d.id: d.data()['noStatus'] == true};
  }

  testWidgets('durum penceresinden kişi kişi gizlenir; sayı güncellenir', (tester) async {
    final env = await TestEnv.create();
    await env.auth.signInWithEmail('demo@arkada.app', 'demo1234');
    await tester.pumpWidget(env.wrap(const Scaffold(body: StatusSheet())));
    await tester.pumpAndSettle();

    final row = find.byKey(const Key('status-audience'));
    expect(row, findsOneWidget);
    expect(find.text('All 6 friends who see your location'), findsOneWidget);
    await tester.ensureVisible(row);
    await tester.tap(row);
    await tester.pumpAndSettle();
    expect(find.text('Who sees my status'), findsOneWidget);
    expect(
      tester.widget<ChoiceChip>(find.byKey(const Key('audience-all'))).selected,
      isTrue,
    );

    await tester.tap(find.byKey(const Key('audience-u_ayse')));
    await tester.pumpAndSettle();
    expect((await hidden(env))['u_ayse'], isTrue);
    expect((await hidden(env))['u_mehmet'], isFalse);
    expect(
      tester.widget<CheckboxListTile>(find.byKey(const Key('audience-u_ayse'))).value,
      isFalse,
    );
    expect(
      tester.widget<ChoiceChip>(find.byKey(const Key('audience-all'))).selected,
      isFalse,
    );
    // Konum paylaşımı değişmedi.
    final ayse = await env.db.doc('users/u_demo/friends/u_ayse').get();
    expect(ayse.data()!['shareLocation'], isTrue);

    await tester.pageBack();
    await tester.pumpAndSettle();
    expect(find.text('5 of the 6 friends who see your location'), findsOneWidget);
  });

  testWidgets('çember çipi: durumu yalnız o çember görür; "Herkes" geri açar', (tester) async {
    final env = await TestEnv.create();
    await env.auth.signInWithEmail('demo@arkada.app', 'demo1234');
    const id = 'c1';
    await env.prefs.setString(
      MyCircles.keyFor('u_demo'),
      encodeCircles(const [
        FriendCircle(id: id, name: 'Aile', emoji: '👪', members: {'u_ayse', 'u_mehmet'}),
      ]),
    );
    await tester.pumpWidget(env.wrap(const Scaffold(body: StatusSheet())));
    await tester.pumpAndSettle();
    await tester.ensureVisible(find.byKey(const Key('status-audience')));
    await tester.tap(find.byKey(const Key('status-audience')));
    await tester.pumpAndSettle();

    final chip = find.byKey(const Key('audience-circle-$id'));
    expect(find.text('👪 Aile'), findsOneWidget);
    await tester.tap(chip);
    await tester.pumpAndSettle();
    expect(await hidden(env), {
      'u_ayse': false,
      'u_mehmet': false,
      'u_zeynep': true,
      'u_can': true,
      'u_elif': true,
      'u_selin': true,
    });
    expect(tester.widget<ChoiceChip>(chip).selected, isTrue);

    await tester.tap(find.byKey(const Key('audience-all')));
    await tester.pumpAndSettle();
    expect((await hidden(env)).values, everyElement(isFalse));
    expect(tester.widget<ChoiceChip>(chip).selected, isFalse);
  });

  testWidgets('konumu görmeyen arkadaşın kutusu kapalı ve açıklamalı', (tester) async {
    final env = await TestEnv.create();
    await env.auth.signInWithEmail('demo@arkada.app', 'demo1234');
    await env.db.doc('users/u_demo/friends/u_can').update({'shareLocation': false});
    await tester.pumpWidget(env.wrap(const Scaffold(body: StatusSheet())));
    await tester.pumpAndSettle();
    expect(find.text('5 of the 6 friends who see your location'), findsNothing);
    expect(find.text('All 5 friends who see your location'), findsOneWidget);
    await tester.ensureVisible(find.byKey(const Key('status-audience')));
    await tester.tap(find.byKey(const Key('status-audience')));
    await tester.pumpAndSettle();
    final can = tester.widget<CheckboxListTile>(find.byKey(const Key('audience-u_can')));
    expect(can.onChanged, isNull);
    expect(can.value, isFalse);
    expect(find.text("Doesn't see your location, so can't see your status either"), findsOneWidget);
  });

  test('arkadaş durumunu benden gizleyince durumu dinlenmez, açınca gelir', () async {
    final env = await TestEnv.create();
    await env.auth.signInWithEmail('demo@arkada.app', 'demo1234');
    final c = ProviderContainer(overrides: [
      backendProvider.overrideWithValue(env.backend),
      sharedPrefsProvider.overrideWithValue(env.prefs),
    ]);
    addTearDown(c.dispose);
    final sub = c.listen(liveStatusProvider('u_ayse'), (_, _) {});
    addTearDown(sub.close);
    Future<void> settle() async {
      for (var i = 0; i < 5; i++) {
        await Future<void>.delayed(Duration.zero);
      }
    }

    await settle();
    expect(c.read(liveStatusProvider('u_ayse'))?.text, "Moda'da kahve, gelen olur mu?");

    // Ayşe kendi tarafında "durumumu görmesin" der.
    await env.db.doc('users/u_ayse/friends/u_demo').update({'noStatus': true});
    await settle();
    expect(c.read(liveStatusProvider('u_ayse')), isNull);
    expect(c.read(friendShowsStatusProvider('u_ayse')).value, isFalse);

    await env.db.doc('users/u_ayse/friends/u_demo').update({'noStatus': false});
    await settle();
    expect(c.read(liveStatusProvider('u_ayse'))?.text, "Moda'da kahve, gelen olur mu?");
  });
}
