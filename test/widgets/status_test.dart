import 'dart:typed_data';

import 'package:arkada_takip/data/models/app_user.dart';
import 'package:arkada_takip/features/friends/friend_sheet.dart';
import 'package:arkada_takip/features/friends/friends_screen.dart';
import 'package:arkada_takip/features/status/status_sheet.dart';
import 'package:arkada_takip/widgets/avatar_renderer.dart';
import 'package:cloud_firestore/cloud_firestore.dart' show Timestamp;
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../integration_test/png_decode.dart';
import 'helpers.dart';

class _Host extends StatelessWidget {
  const _Host({required this.sheet});
  final Widget sheet;
  @override
  Widget build(BuildContext context) => Scaffold(
        body: Center(
          child: TextButton(
            key: const Key('host-open'),
            onPressed: () => showModalBottomSheet<void>(
              context: context,
              isScrollControlled: true,
              builder: (_) => sheet,
            ),
            child: const Text('open'),
          ),
        ),
      );
}

/// Telefon boyutunda ekran (liste ve kart sığsın).
void _phone(WidgetTester tester) {
  tester.view.physicalSize = const Size(1080, 2400);
  tester.view.devicePixelRatio = 2.5;
  addTearDown(tester.view.reset);
}

void main() {
  testWidgets('durum kartı: hazır durum + süre seç, paylaş; sonra kaldır', (tester) async {
    _phone(tester);
    final env = await TestEnv.create();
    await env.auth.signInWithEmail('demo@arkada.app', 'demo1234');
    await tester.pumpWidget(env.wrap(const _Host(sheet: StatusSheet())));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('host-open')));
    await tester.pumpAndSettle();
    expect(find.text('What are you up to?'), findsOneWidget);
    // Seçim yokken paylaşılamaz.
    final share = find.byKey(const Key('status-share'));
    expect(tester.widget<FilledButton>(share).onPressed, isNull);
    expect(find.byKey(const Key('status-clear')), findsNothing);

    await tester.tap(find.byKey(const Key('status-preset-studying')));
    await tester.tap(find.byKey(const Key('status-hours-1')));
    await tester.enterText(find.byKey(const Key('status-text')), 'Kütüphane 3. kat');
    await tester.pump();
    await tester.tap(share);
    await tester.pumpAndSettle();
    expect(find.text('What are you up to?'), findsNothing);

    final doc = (await env.db.doc('statuses/u_demo').get()).data()!;
    expect(doc['emoji'], '📚');
    expect(doc['preset'], 'studying');
    expect(doc['text'], 'Kütüphane 3. kat');
    expect(doc['hours'], 1);

    // Yeniden açınca mevcut durum dolu gelir; "kaldır" siler.
    await tester.tap(find.byKey(const Key('host-open')));
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('status-line-u_demo')), findsOneWidget);
    expect(find.textContaining('Kütüphane 3. kat'), findsWidgets);
    await tester.tap(find.byKey(const Key('status-clear')));
    await tester.pumpAndSettle();
    expect((await env.db.doc('statuses/u_demo').get()).exists, isFalse);
  });

  testWidgets('arkadaş listesi ve kartı durumu gösterir; süresi dolan ve gizleyenin görünmez',
      (tester) async {
    _phone(tester);
    final env = await TestEnv.create();
    await env.auth.signInWithEmail('demo@arkada.app', 'demo1234');
    // Süresi dolmuş durum (5 saat önce, 1 saatlik).
    await env.db.doc('statuses/u_can').set({
      'emoji': '🏃',
      'preset': 'sport',
      'hours': 1,
      'updatedAt': Timestamp.fromDate(DateTime.now().subtract(const Duration(hours: 5))),
    });
    // Konumunu benden gizleyen Selin'in durumu da görünmez.
    await env.db.doc('statuses/u_selin').set({
      'emoji': '🎧',
      'preset': 'alone',
      'hours': 3,
      'updatedAt': Timestamp.now(),
    });
    await tester.pumpWidget(env.wrap(const FriendsScreen()));
    await tester.pumpAndSettle();
    expect(find.text('📖 Reading'), findsOneWidget); // Zeynep (seed)
    expect(find.text('🙋 Free, come join!'), findsOneWidget); // Mehmet (seed)
    expect(find.text("☕ Moda'da kahve, gelen olur mu?"), findsOneWidget); // Ayşe: kendi metni
    expect(find.textContaining('Working out'), findsNothing);
    expect(find.textContaining('me-time'), findsNothing);

    await tester.tap(find.text('Zeynep Demir'));
    await tester.pumpAndSettle();
    expect(find.byType(FriendSheet), findsOneWidget);
    expect(
      find.descendant(
        of: find.byType(FriendSheet),
        matching: find.textContaining(RegExp(r'📖 Reading · until ')),
      ),
      findsOneWidget,
    );
  });

  test('harita avatarı: durum rozeti çizilir (Dart yedek yolu)', () async {
    TestWidgetsFlutterBinding.ensureInitialized();
    const u = AppUser(uid: 'u1', displayName: 'Ali Veli', emoji: '🌸');
    final plain = await AvatarRenderer.renderInDart(u);
    final badged = await AvatarRenderer.renderInDart(u, badge: '📖');
    expect(badged, isA<Uint8List>());
    expect(badged.length, isNot(plain.length));
    // Rozet haritada okunabilecek kadar iri: beyaz kenar merkezden 24 px
    // uzakta hâlâ beyaz, ortada emoji (test yazı tipinde glif) var.
    final img = decodePng(badged);
    const c = AvatarRenderer.badgeCenter;
    expect(img.at(c.dx - 24, c.dy), [255, 255, 255, 255]);
    var glyph = false;
    for (var dx = -12; dx <= 12 && !glyph; dx++) {
      for (var dy = -12; dy <= 12 && !glyph; dy++) {
        final px = img.at(c.dx + dx, c.dy + dy);
        glyph = px[3] > 200 && px.take(3).any((v) => v < 160);
      }
    }
    expect(glyph, isTrue, reason: 'rozetin ortasında emoji/glif yok');
    expect(AvatarRenderer.badgeRadius, greaterThanOrEqualTo(26));
    // Rozetsiz tuvalde aynı köşe boş (rozet gerçekten çiziliyor).
    expect(decodePng(plain).at(c.dx + 20, c.dy - 20)[3], lessThan(40));
  });
}
