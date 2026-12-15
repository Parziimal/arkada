// Arkadaş arama sürerken sayfa kapanırsa atılmış ekranda setState çağrılmamalı.
import 'dart:async';

import 'package:arkada/data/models/app_user.dart';
import 'package:arkada/data/repositories/user_repository.dart';
import 'package:arkada/features/friends/friends_screen.dart';
import 'package:arkada/state/providers.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import 'helpers.dart';

class _SlowUsers extends UserRepository {
  _SlowUsers(super.db);

  final pending = Completer<List<AppUser>>();

  @override
  Future<List<AppUser>> search(String query) => pending.future;
}

void main() {
  testWidgets('arama bitmeden sayfa kapanırsa hata yok', (tester) async {
    final env = await TestEnv.create();
    await env.auth.signInWithEmail('demo@arkada.app', 'demo1234');
    final users = _SlowUsers(env.db);
    final show = ValueNotifier(true);
    await tester.pumpWidget(env.wrap(
      ValueListenableBuilder<bool>(
        valueListenable: show,
        builder: (_, on, _) =>
            Scaffold(body: on ? const AddFriendSheet() : const SizedBox()),
      ),
      overrides: [userRepoProvider.overrideWithValue(users)],
    ));
    await tester.pump();
    await tester.enterText(find.byKey(const Key('friend-search')), 'ayse@arkada.app');
    await tester.tap(find.byIcon(Icons.arrow_forward));
    await tester.pump();

    show.value = false;
    await tester.pump();
    users.pending.complete(const []);
    await tester.pump();
    expect(tester.takeException(), isNull);
  });
}
