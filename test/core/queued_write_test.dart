// D142: çevrimdışıyken bitmeyen Firestore yazımını arayüz sonsuza dek beklemez.
import 'dart:async';

import 'package:arkada/core/async/queued_write.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  const wait = Duration(milliseconds: 20);

  test('süre içinde biten yazım: done', () async {
    expect(await awaitOrQueue(Future<void>.value(), wait: wait), WriteOutcome.done);
  });

  test('bitmeyen yazım (çevrimdışı): süre dolunca queued', () async {
    final never = Completer<void>();
    expect(await awaitOrQueue(never.future, wait: wait), WriteOutcome.queued);
  });

  test('süre içinde gelen hata olduğu gibi fırlatılır', () async {
    expect(
      awaitOrQueue(Future<void>.error(StateError('reddedildi')), wait: wait),
      throwsStateError,
    );
  });

  test('süre dolduktan sonra gelen hata yutulur (işlenmemiş hata yok)', () async {
    final late = Completer<void>();
    expect(await awaitOrQueue(late.future, wait: wait), WriteOutcome.queued);
    late.completeError(StateError('sonradan reddedildi'));
    // Test bölgesi işlenmemiş hatayı yakalasaydı bu test düşerdi.
    await Future<void>.delayed(const Duration(milliseconds: 10));
  });

  test('Future<String> gibi değer döndüren yazımlar da beklenebilir', () async {
    expect(await awaitOrQueue(Future.value('id'), wait: wait), WriteOutcome.done);
  });
}
