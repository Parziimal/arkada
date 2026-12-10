import 'dart:async';

import 'package:arkada_takip/core/async/coalescing_runner.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('iş sürerken gelen çağrılar tek bir ek tura iner', () async {
    var runs = 0;
    var gate = Completer<void>();
    final r = CoalescingRunner(() async {
      runs++;
      await gate.future;
    });

    final first = r.run();
    expect(r.isRunning, isTrue);
    // İlk iş sürerken 10 güncelleme gelir.
    for (var i = 0; i < 10; i++) {
      await r.run();
    }
    expect(runs, 1);

    final g1 = gate;
    gate = Completer<void>();
    g1.complete(); // ilk tur bitti → tek ek tur başlar
    await Future<void>.delayed(Duration.zero);
    expect(runs, 2);
    gate.complete();
    await first;
    expect(runs, 2, reason: '10 çağrı 11 tur değil, 2 tur');
    expect(r.isRunning, isFalse);
  });

  test('ek tur güncel veriyi okur', () async {
    var value = 0;
    final seen = <int>[];
    final gate = Completer<void>();
    final r = CoalescingRunner(() async {
      seen.add(value);
      if (seen.length == 1) await gate.future;
    });
    final first = r.run();
    value = 1;
    unawaited(r.run());
    value = 2;
    unawaited(r.run());
    gate.complete();
    await first;
    expect(seen, [0, 2]);
  });

  test('hata sonrası kilit açılır', () async {
    var fail = true;
    var runs = 0;
    final r = CoalescingRunner(() async {
      runs++;
      if (fail) throw StateError('x');
    });
    await expectLater(r.run(), throwsStateError);
    expect(r.isRunning, isFalse);
    fail = false;
    await r.run();
    expect(runs, 2);
  });
}
