import 'dart:async';

import 'package:arkada_takip/core/async/settled_online.dart';
import 'package:flutter_test/flutter_test.dart';

/// D64: kısa kopmalar "çevrimdışı" şeridini yakmaz; uzun kopma yakar.
void main() {
  const delay = Duration(milliseconds: 60);
  Future<void> wait(int ms) => Future<void>.delayed(Duration(milliseconds: ms));

  test('çevrimiçi hemen, çevrimdışı ancak süre dolunca; aynı değer tekrarlanmaz', () async {
    final source = StreamController<bool>();
    final seen = <bool>[];
    final sub = settledOnline(source.stream, delay: delay).listen(seen.add);

    source.add(false); // açılış: önbellekten gelen ilk görüntü
    await wait(20);
    source.add(true); // sunucu yetişti
    await wait(100);
    expect(seen, [true]);

    source.add(true);
    source.add(false);
    await wait(20);
    expect(seen, [true], reason: 'kısa kopma');
    source.add(true);
    await wait(100);
    expect(seen, [true]);

    source.add(false);
    source.add(false);
    await wait(100);
    expect(seen, [true, false]);
    source.add(true);
    await wait(5);
    expect(seen, [true, false, true]);

    await sub.cancel();
    await source.close();
  });

  test('kaynak kapanınca bekleyen zamanlayıcı kapalı akışa yazmaz', () async {
    final source = StreamController<bool>();
    final seen = <bool>[];
    var done = false;
    settledOnline(source.stream, delay: delay).listen(seen.add, onDone: () => done = true);
    source.add(false);
    await source.close();
    await wait(100);
    expect(done, isTrue);
    expect(seen, isEmpty);
  });
}
