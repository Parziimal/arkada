import 'package:arkada_takip/data/models/meetup.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter_test/flutter_test.dart';

/// D60: buluşmaya giderken ilerleme yalnız anlamlı değişince yazılır.
void main() {
  final t0 = DateTime(2026, 12, 10, 20);
  MeetupProgress p(double m, double eta, {int s = 0, bool arrived = false}) => MeetupProgress(
        distanceM: m,
        etaS: eta,
        updatedAt: t0.add(Duration(seconds: s)),
        arrived: arrived,
      );

  test('ilk ilerleme ve varış her zaman yazılır', () {
    expect(p(800, 600).worthPublishingAfter(null), isTrue);
    expect(p(20, 0, s: 30, arrived: true).worthPublishingAfter(p(30, 20)), isTrue);
  });

  test('yerinde beklerken (ışıkta, kapıda) 30 sn\'de bir aynı sayı yazılmaz', () {
    final first = p(800, 600);
    expect(p(795, 596, s: 30).worthPublishingAfter(first), isFalse);
    expect(p(790, 590, s: 60).worthPublishingAfter(first), isFalse);
  });

  test('25 m+ ilerleme ya da 1 dk+ süre farkı yazılır', () {
    final first = p(800, 600);
    expect(p(770, 590, s: 30).worthPublishingAfter(first), isTrue);
    expect(p(795, 700, s: 30).worthPublishingAfter(first), isTrue);
  });

  test('hiç değişmese de 5 dk\'da bir tazelenir', () {
    final first = p(800, 600);
    expect(p(800, 600, s: 299).worthPublishingAfter(first), isFalse);
    expect(p(800, 600, s: 300).worthPublishingAfter(first), isTrue);
  });

  test('zaman sunucu saatiyle yazılır; henüz gelmediyse şimdi sayılır', () {
    final m = p(800, 600).toMap();
    expect(m.keys.toSet(), {'distanceM', 'etaS', 'updatedAt', 'arrived'});
    expect(m['updatedAt'], isA<FieldValue>());
    final read = MeetupProgress.fromMap({'distanceM': 800, 'etaS': 600, 'updatedAt': null});
    expect(DateTime.now().difference(read.updatedAt).inSeconds, lessThan(5));
  });
}
