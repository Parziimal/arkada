// D155: güncellemeden sonra bir kez "Yenilikler"; ilk kurulumda değil.
import 'package:arkada/features/settings/whats_new.dart';
import 'package:arkada/l10n/gen/app_localizations.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'helpers.dart';

void main() {
  test('ilk kurulum: görüldü sayılır, pencere çıkmaz', () async {
    SharedPreferences.setMockInitialValues({});
    final prefs = await SharedPreferences.getInstance();
    markFreshInstallSeen(prefs, version: '0.1.73');
    expect(prefs.getString(whatsNewSeenKey), '0.1.73');
    // Karşılamayı bitirdikten sonra da aynı sürümde çıkmaz.
    await prefs.setBool('onboardingDone', true);
    expect(shouldShowWhatsNew(prefs, version: '0.1.73'), isFalse);
    // Bir sonraki güncellemede çıkar.
    expect(shouldShowWhatsNew(prefs, version: '0.1.74'), isTrue);
  });

  test('kaydı olmayan eski kullanıcı güncelleyince görür; yerel derlemede hiç çıkmaz', () async {
    SharedPreferences.setMockInitialValues({'onboardingDone': true});
    final prefs = await SharedPreferences.getInstance();
    markFreshInstallSeen(prefs, version: '0.1.73');
    expect(prefs.containsKey(whatsNewSeenKey), isFalse);
    expect(shouldShowWhatsNew(prefs, version: '0.1.73'), isTrue);
    expect(shouldShowWhatsNew(prefs, version: ''), isFalse);
    markFreshInstallSeen(prefs, version: '');
    expect(prefs.containsKey(whatsNewSeenKey), isFalse);
  });

  test('liste kısa ve dolu', () {
    for (final lang in ['tr', 'en']) {
      final items = whatsNewItems(lookupAppLocalizations(Locale(lang)));
      expect(items.length, inInclusiveRange(3, 6));
      for (final (emoji, title, body) in items) {
        expect([emoji, title, body].every((s) => s.isNotEmpty), isTrue);
      }
    }
  });

  testWidgets('Yenilikler penceresi açılır ve kapanır', (tester) async {
    final env = await TestEnv.create(locale: 'tr');
    await tester.pumpWidget(env.wrap(
      Builder(
        builder: (context) => Scaffold(
          body: Center(
            child: Consumer(
              builder: (context, ref, _) => TextButton(
                onPressed: () => WhatsNewSheet.open(context, ref),
                child: const Text('aç'),
              ),
            ),
          ),
        ),
      ),
      locale: 'tr',
    ));
    await tester.tap(find.text('aç'));
    await tester.pumpAndSettle();
    expect(find.text('Yenilikler'), findsOneWidget);
    expect(find.text('İleri saatli buluşma'), findsOneWidget);
    await tester.tap(find.byKey(const Key('whats-new-ok')));
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('whats-new-sheet')), findsNothing);
  });
}
