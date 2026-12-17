// D153: ileri saatli buluşma — saat seçimi, başlangıç yazısı, süre başlangıçtan.
import 'package:arkada/features/meetups/create_meetup_sheet.dart';
import 'package:arkada/core/geo/geo.dart';
import 'package:arkada/data/models/meetup.dart';
import 'package:arkada/features/meetups/meetup_detail_screen.dart';
import 'package:arkada/features/meetups/meetups_screen.dart';
import 'package:arkada/l10n/gen/app_localizations.dart';
import 'package:arkada/widgets/time_format.dart';
import 'package:cloud_firestore/cloud_firestore.dart' show Timestamp;
import 'package:flutter/services.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import 'helpers.dart';

Future<void> _settle(WidgetTester tester, {int rounds = 10}) async {
  for (var i = 0; i < rounds; i++) {
    await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 20)));
    await tester.pump(const Duration(milliseconds: 100));
  }
}

void main() {
  setUp(rootBundle.clear);

  test('önerilen saat bir sonraki buçuk; geçmiş saat yarına, çok yakını "şimdi"', () {
    expect(nextHalfHour(DateTime(2026, 12, 17, 19, 10)), DateTime(2026, 12, 17, 19, 30));
    expect(nextHalfHour(DateTime(2026, 12, 17, 19, 40)), DateTime(2026, 12, 17, 20));
    expect(nextHalfHour(DateTime(2026, 12, 17, 23, 50)), DateTime(2026, 12, 18));
    final now = DateTime(2026, 12, 17, 18, 0);
    expect(startFor(const TimeOfDay(hour: 19, minute: 0), now), DateTime(2026, 12, 17, 19));
    expect(startFor(const TimeOfDay(hour: 9, minute: 30), now), DateTime(2026, 12, 18, 9, 30));
    expect(startFor(const TimeOfDay(hour: 18, minute: 2), now), isNull);
    expect(startFor(const TimeOfDay(hour: 17, minute: 58), now), isNull);
  });

  test('gün yazısı: bugün, yarın, sonrası tarihle', () async {
    await initializeDateFormatting('tr');
    final l = lookupAppLocalizations(const Locale('tr'));
    final now = DateTime(2026, 12, 17, 18);
    expect(dayAndTime(l, 'tr', DateTime(2026, 12, 17, 19), now, '19:00'), 'bugün 19:00');
    expect(dayAndTime(l, 'tr', DateTime(2026, 12, 18, 9), now, '09:00'), 'yarın 09:00');
    expect(dayAndTime(l, 'tr', DateTime(2026, 12, 19, 9), now, '09:00'), contains('19'));
    expect(capitalized('yarın 09:00', 'tr'), 'Yarın 09:00');
    expect(capitalized('iki', 'tr'), 'İki');
  });

  testWidgets('saat seçilir; belgeye başlangıç yazılır, süre başlangıçtan sayılır', (tester) async {
    tester.view.physicalSize = const Size(1080, 2400);
    tester.view.devicePixelRatio = 2.625;
    addTearDown(tester.view.reset);
    final env = await TestEnv.create();
    await env.prefs.setBool('onboardingDone', true);
    await env.auth.signInWithEmail('demo@arkada.app', 'demo1234');
    await tester.pumpWidget(env.wrap(Builder(
      builder: (context) => Scaffold(
        body: Center(
          child: TextButton(
            onPressed: () => Navigator.of(context).push(MaterialPageRoute<void>(
              builder: (_) => const Scaffold(body: CreateMeetupSheet(point: raceMeetupPoint)),
            )),
            child: const Text('aç'),
          ),
        ),
      ),
    )));
    await tester.tap(find.text('aç'));
    await _settle(tester);
    expect(find.text('Pick a time'), findsOneWidget);
    expect(find.text('Counted from the start time.'), findsNothing);

    await tester.tap(find.byKey(const Key('invite-u_ayse')));
    await tester.tap(find.byKey(const Key('meetup-when-later')));
    await tester.pumpAndSettle();
    await tester.tap(find.text('OK'));
    await tester.pumpAndSettle();
    expect(find.text('Pick a time'), findsNothing);
    expect(find.text('Counted from the start time.'), findsOneWidget);

    await tester.ensureVisible(find.byKey(const Key('create-meetup')));
    await tester.tap(find.byKey(const Key('create-meetup')));
    await _settle(tester);
    final snap = (await env.db.collection('meetups').where('ownerId', isEqualTo: 'u_demo').get())
        .docs
        .single;
    final doc = snap.data();
    final starts = (doc['startsAt'] as Timestamp).toDate();
    final ends = (doc['expiresAt'] as Timestamp).toDate();
    expect(starts.isAfter(DateTime.now().add(const Duration(minutes: 29))), isTrue);
    expect(starts.minute % 30, 0);
    expect(ends.difference(starts), const Duration(hours: 2));

    // Listede kalan süre yerine başlangıç yazar.
    await tester.pumpWidget(env.wrap(const MeetupsScreen()));
    await _settle(tester);
    final line = tester.widget<Text>(find.byKey(Key('meetup-where-${snap.id}'))).data!;
    expect(line, contains('Starts t'));
    expect(line, isNot(contains('Ends in')));
  });

  test('paylaşılan metin: başlık, başlangıç, harita bağlantısı (D156)', () {
    final l = lookupAppLocalizations(const Locale('tr'));
    final m = Meetup(
      id: 'm1',
      ownerId: 'u_demo',
      ownerName: 'Demo',
      title: 'Moda sahil',
      point: const GeoPoint(40.98, 29.025),
      expiresAt: DateTime(2026, 12, 17, 21),
      active: true,
      invitees: const ['u_demo'],
      participants: const {},
    );
    expect(meetupShareText(l, m, 'bugün 19:00'),
        'Buluşalım: Moda sahil\nBaşlangıç: bugün 19:00\n'
        'https://www.google.com/maps/search/?api=1&query=40.980000%2C29.025000');
    expect(meetupShareText(l, m, null).split('\n'), hasLength(2));
  });
}
