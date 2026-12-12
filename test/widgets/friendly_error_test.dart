// D95: sürümde gri kutu yerine "Bu bölüm gösterilemedi · Tekrar dene".
import 'package:arkada/l10n/gen/app_localizations.dart';
import 'package:arkada/widgets/friendly_error.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';

/// İlk çizimde hata verir, sonrakilerde düzgün çizilir.
class _Flaky extends StatelessWidget {
  const _Flaky(this.fails);

  final List<bool> fails;

  @override
  Widget build(BuildContext context) {
    if (fails.isNotEmpty && fails.removeAt(0)) throw StateError('bozuk parça');
    return const Text('düzgün');
  }
}

void main() {
  late ErrorWidgetBuilder previous;
  setUp(() {
    previous = ErrorWidget.builder;
    ErrorWidget.builder = (d) => FriendlyError(details: d);
  });
  tearDown(() => ErrorWidget.builder = previous);

  testWidgets('hata kartı çıkar; Tekrar dene aynı parçayı yeniden çizer', (tester) async {
    await tester.pumpWidget(MaterialApp(
      locale: const Locale('tr'),
      supportedLocales: AppLocalizations.supportedLocales,
      localizationsDelegates: AppLocalizations.localizationsDelegates,
      home: Scaffold(body: _Flaky([true])),
    ));
    expect(tester.takeException(), isStateError);
    expect(find.byKey(const Key('friendly-error')), findsOneWidget);
    expect(find.text('Bu bölüm gösterilemedi'), findsOneWidget);
    // Ana ekrandayız: geri gidilecek yer yok.
    expect(find.byKey(const Key('friendly-error-home')), findsNothing);

    await tester.tap(find.byKey(const Key('friendly-error-retry')));
    await tester.pump();
    expect(find.text('düzgün'), findsOneWidget);
    expect(find.byKey(const Key('friendly-error')), findsNothing);
  });

  testWidgets('alt ekranda hata: Ana ekrana dön (İngilizce)', (tester) async {
    await tester.pumpWidget(MaterialApp(
      home: Builder(
        builder: (context) => Scaffold(
          body: TextButton(
            onPressed: () => Navigator.of(context).push(MaterialPageRoute<void>(
              builder: (_) => Scaffold(body: _Flaky([true, true, true])),
            )),
            child: const Text('aç'),
          ),
        ),
      ),
    ));
    await tester.tap(find.text('aç'));
    await tester.pumpAndSettle();
    expect(tester.takeException(), isStateError);
    expect(find.text("This part couldn't be shown"), findsOneWidget);
    await tester.tap(find.byKey(const Key('friendly-error-home')));
    await tester.pumpAndSettle();
    expect(find.text('aç'), findsOneWidget);
    expect(find.byKey(const Key('friendly-error')), findsNothing);
  });

  testWidgets('dar bir yerde yalnız simge; taşma yok', (tester) async {
    await tester.pumpWidget(MaterialApp(
      home: Scaffold(
        body: Center(child: SizedBox(width: 40, height: 40, child: _Flaky([true]))),
      ),
    ));
    expect(tester.takeException(), isStateError);
    expect(find.byIcon(Icons.error_outline_rounded), findsOneWidget);
    expect(find.byKey(const Key('friendly-error')), findsNothing);
    expect(tester.takeException(), isNull);
  });

  testWidgets('MaterialApp dışında da çizilir (yön ve Material atası yok)', (tester) async {
    await tester.pumpWidget(const FriendlyError());
    expect(tester.takeException(), isNull);
    expect(find.byKey(const Key('friendly-error')), findsOneWidget);
  });

  testWidgets('erişilebilirlik: dokunma alanları ve kontrast', (tester) async {
    final handle = tester.ensureSemantics();
    await tester.pumpWidget(MaterialApp(
      home: Scaffold(body: _Flaky([true])),
    ));
    expect(tester.takeException(), isStateError);
    await expectLater(tester, meetsGuideline(androidTapTargetGuideline));
    await expectLater(tester, meetsGuideline(labeledTapTargetGuideline));
    await expectLater(tester, meetsGuideline(textContrastGuideline));
    handle.dispose();
  });
}
