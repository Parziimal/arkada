import 'package:arkada/features/friends/friend_sheet.dart';
import 'package:arkada/features/friends/friends_screen.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

import 'helpers.dart';

/// Dokunsal geri bildirim (GELISTIRME_PLANI §4.7, D90): platform kanalına
/// giden titreşim çağrılarını kaydeder.
List<String> _recordHaptics(WidgetTester tester) {
  final calls = <String>[];
  tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
    SystemChannels.platform,
    (call) async {
      if (call.method == 'HapticFeedback.vibrate') calls.add('${call.arguments}');
      return null;
    },
  );
  addTearDown(() => tester.binding.defaultBinaryMessenger
      .setMockMethodCallHandler(SystemChannels.platform, null));
  return calls;
}

void main() {
  testWidgets('arkadaşlık isteğini kabul: hafif titreşim', (tester) async {
    final env = await TestEnv.create();
    await env.auth.signInWithEmail('demo@arkada.app', 'demo1234');
    final haptics = _recordHaptics(tester);
    await tester.pumpWidget(env.wrap(const FriendsScreen()));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('accept-u_deniz')));
    await tester.pumpAndSettle();
    expect(haptics, ['HapticFeedbackType.lightImpact']);
  });

  testWidgets('"Geliyorum": hafif titreşim', (tester) async {
    final env = await TestEnv.create();
    await env.auth.signInWithEmail('demo@arkada.app', 'demo1234');
    final haptics = _recordHaptics(tester);
    await tester.pumpWidget(env.wrap(const Scaffold(body: FriendSheet(uid: 'u_mehmet'))));
    await tester.pumpAndSettle();
    final coming = find.byKey(const Key('reply-coming'));
    await tester.ensureVisible(coming);
    await tester.tap(coming);
    await tester.pumpAndSettle();
    expect(haptics, ['HapticFeedbackType.lightImpact']);
  });
}
