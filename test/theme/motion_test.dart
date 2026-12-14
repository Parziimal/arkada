// D128: alt pencereler yay eğrisiyle açılır (hafif sekme), "animasyonları
// kaldır" açıksa doğrudan; dokunulan avatarın zıplama eğrisi.
import 'package:arkada/theme/motion.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

void main() {
  test('yay eğrisi 0\'dan 1\'e, hedefi biraz geçip geri oturur', () {
    const c = SpringCurve();
    expect(c.transform(0), 0);
    expect(c.transform(1), 1);
    final values = [for (var i = 0; i <= 100; i++) c.transform(i / 100)];
    final peak = values.reduce((a, b) => a > b ? a : b);
    expect(peak, inInclusiveRange(1.01, 1.05), reason: 'küçük sekme (~%3)');
    final firstOver = values.indexWhere((v) => v >= 1);
    expect(firstOver, inInclusiveRange(40, 65), reason: 'hedefe sürenin yarısında varır');
    for (var i = 1; i <= firstOver; i++) {
      expect(values[i], greaterThan(values[i - 1]), reason: 'varana dek hep ilerler');
    }
    expect((values[95] - 1).abs(), lessThan(0.01), reason: 'sonda oturmuş');
  });

  test('avatar zıplaması: büyür, hafif çöker, eski boyuna döner', () {
    expect(avatarPop(0), 1);
    expect(avatarPop(1), 1);
    final s = [for (var i = 0; i <= 100; i++) avatarPop(i / 100)];
    final max = s.reduce((a, b) => a > b ? a : b);
    final min = s.reduce((a, b) => a < b ? a : b);
    expect(max, inInclusiveRange(1.10, 1.2));
    expect(min, inInclusiveRange(0.9, 0.99));
    expect(s.indexOf(max), lessThan(s.indexOf(min)), reason: 'önce büyür, sonra çöker');
  });

  Future<double Function()> openSheet(WidgetTester tester) async {
    late BuildContext ctx;
    await tester.pumpWidget(MaterialApp(
      home: Builder(builder: (c) {
        ctx = c;
        return const SizedBox.expand();
      }),
    ));
    showModalBottomSheet<void>(
      context: ctx,
      sheetAnimationStyle: sheetMotion(ctx),
      builder: (_) => const SizedBox(key: Key('sheet'), height: 300),
    );
    await tester.pump();
    return () => tester.getTopLeft(find.byKey(const Key('sheet'))).dy;
  }

  testWidgets('alt pencere yayla açılır: hedefi az geçer, sonra yerine oturur', (tester) async {
    final top = await openSheet(tester);
    final tops = <double>[];
    for (var i = 0; i < 30; i++) {
      await tester.pump(const Duration(milliseconds: 16));
      tops.add(top());
    }
    await tester.pumpAndSettle();
    final rest = top();
    final highest = tops.reduce((a, b) => a < b ? a : b);
    expect(highest, lessThan(rest), reason: 'bir an yerinin biraz üstüne çıktı: $tops');
    expect(rest - highest, lessThan(300 * 0.05), reason: 'sekme küçük');
  });

  testWidgets('"animasyonları kaldır" açıkken alt pencere doğrudan yerinde', (tester) async {
    tester.platformDispatcher.accessibilityFeaturesTestValue =
        const FakeAccessibilityFeatures(disableAnimations: true);
    addTearDown(tester.platformDispatcher.clearAccessibilityFeaturesTestValue);
    final top = await openSheet(tester);
    await tester.pump();
    final first = top();
    await tester.pumpAndSettle();
    expect(top(), first);
  });

  test('stil: yay 420 ms, kapanış varsayılan', () {
    expect(sheetSpring.duration, const Duration(milliseconds: 420));
    expect(sheetSpring.curve, isA<SpringCurve>());
    expect(sheetSpring.reverseCurve, isNull);
    expect(AnimationStyle.noAnimation.duration, Duration.zero);
  });
}
