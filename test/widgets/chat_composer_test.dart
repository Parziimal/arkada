// Sohbet yazma kutusu: gönderim sürerken ekran kapanırsa atılmış
// denetleyiciye dokunulmamalı (CI #56 Firebase E2E).
import 'dart:async';

import 'package:arkada/features/chat/chat_widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import 'helpers.dart';

void main() {
  testWidgets('gönderim bitmeden ekran kapanırsa hata yok', (tester) async {
    final env = await TestEnv.create();
    final done = Completer<bool>();
    final show = ValueNotifier(true);
    await tester.pumpWidget(env.wrap(
      ValueListenableBuilder<bool>(
        valueListenable: show,
        builder: (_, on, _) => Scaffold(
          body: on
              ? ChatComposer(
                  quickReplies: const [],
                  sending: false,
                  onSend: (_) => done.future,
                  onLocation: () {},
                )
              : const SizedBox(),
        ),
      ),
    ));
    await tester.enterText(find.byKey(const Key('chat-input')), 'merhaba');
    await tester.tap(find.byKey(const Key('chat-send')));
    await tester.pump();

    show.value = false;
    await tester.pump();
    done.complete(true);
    await tester.pump();
    expect(tester.takeException(), isNull);
  });

  testWidgets('başarılı gönderimde kutu temizlenir', (tester) async {
    final env = await TestEnv.create();
    await tester.pumpWidget(env.wrap(
      Scaffold(
        body: ChatComposer(
          quickReplies: const [],
          sending: false,
          onSend: (_) async => true,
          onLocation: () {},
        ),
      ),
    ));
    await tester.enterText(find.byKey(const Key('chat-input')), 'merhaba');
    await tester.tap(find.byKey(const Key('chat-send')));
    await tester.pump();
    expect(find.text('merhaba'), findsNothing);
  });
}
