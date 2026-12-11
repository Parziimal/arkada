import 'package:arkada_takip/core/geo/geo.dart';
import 'package:arkada_takip/data/models/meetup.dart';
import 'package:arkada_takip/data/repositories/meetup_repository.dart';
import 'package:cloud_firestore/cloud_firestore.dart' hide GeoPoint;
import 'package:fake_cloud_firestore/fake_cloud_firestore.dart';
import 'package:flutter_test/flutter_test.dart';

/// D67: varış sırası ve yarış modu.
void main() {
  final now = DateTime(2026, 12, 11, 19);
  final t0 = DateTime(2026, 12, 11, 18, 42);

  MeetupProgress p(double m, double eta, {Duration ago = Duration.zero, bool arrived = false}) =>
      MeetupProgress(distanceM: m, etaS: eta, updatedAt: now.subtract(ago), arrived: arrived);

  Meetup meetup({
    Map<String, ParticipantStatus> participants = const {},
    Map<String, MeetupProgress> progress = const {},
    Map<String, DateTime> arrivals = const {},
  }) =>
      Meetup(
        id: 'm',
        ownerId: 'ali',
        ownerName: 'Ali',
        title: 'Yarış',
        point: const GeoPoint(41, 29),
        expiresAt: now.add(const Duration(hours: 1)),
        active: true,
        invitees: const ['ali', 'banu', 'cem', 'deniz', 'ece', 'fatih', 'gul'],
        participants: participants,
        progress: progress,
        arrivals: arrivals,
        race: true,
      );

  test('önce varanlar (sırayla, ilkine göre fark), sonra yoldakiler (ETA), '
      'bilgisi olmayan, davetli, gelmeyen', () {
    const a = ParticipantStatus.accepted;
    final m = meetup(
      participants: {
        'banu': a,
        'cem': a,
        'deniz': a,
        'ece': ParticipantStatus.declined,
        'fatih': a,
        // gul: davetli (yanıt yok)
      },
      arrivals: {
        'cem': t0.add(const Duration(minutes: 3, seconds: 20)),
        'banu': t0,
      },
      progress: {
        'deniz': p(900, 120),
        'ali': p(2500, 300),
        // 20 dk önceki bilgi "yolda" sayılmaz.
        'fatih': p(100, 20, ago: const Duration(minutes: 20)),
      },
    );
    final s = m.standings(now);
    expect([for (final x in s) x.uid], ['banu', 'cem', 'deniz', 'ali', 'fatih', 'gul', 'ece']);
    expect([for (final x in s) x.kind], [
      StandingKind.arrived,
      StandingKind.arrived,
      StandingKind.enRoute,
      StandingKind.enRoute,
      StandingKind.noInfo,
      StandingKind.invited,
      StandingKind.declined,
    ]);
    expect(s[0].place, 1);
    expect(s[0].behind, Duration.zero);
    expect(s[1].place, 2);
    expect(s[1].behind, const Duration(minutes: 3, seconds: 20));
    expect(s[2].place, isNull);
    expect(s[2].progress!.etaS, 120);
  });

  test('benim canlı tahminim yayınlanmış eski bilgimin yerine geçer', () {
    final m2 = Meetup(
      id: 'm',
      ownerId: 'ali',
      ownerName: 'Ali',
      title: 'Kahve',
      point: const GeoPoint(41, 29),
      expiresAt: now.add(const Duration(hours: 1)),
      active: true,
      invitees: const ['ali', 'banu'],
      participants: const {'banu': ParticipantStatus.accepted},
      progress: {'ali': p(2500, 300), 'banu': p(800, 100)},
    );
    expect([for (final x in m2.standings(now)) x.uid], ['banu', 'ali']);
    expect([for (final x in m2.standings(now, me: 'ali', mine: p(300, 40))) x.uid], ['ali', 'banu']);
  });

  test('varış kaydı yoksa "vardı" diye yayınlanmış ilerleme de varış sayılır', () {
    final m = meetup(
      participants: {'banu': ParticipantStatus.accepted},
      progress: {'banu': p(10, 0, ago: const Duration(minutes: 30), arrived: true)},
      arrivals: {'ali': now.subtract(const Duration(minutes: 10))},
    );
    final s = m.standings(now);
    expect([for (final x in s.take(2)) x.uid], ['banu', 'ali']);
    expect(s[1].behind, const Duration(minutes: 20));
  });

  test('belgeden okunur: yarış modu, varışlar; eski belge ve bekleyen sunucu saati', () async {
    final db = FakeFirebaseFirestore();
    final repo = MeetupRepository(db);
    final id = await repo.create(
      ownerId: 'ali',
      ownerName: 'Ali',
      title: 'Yarış',
      point: const GeoPoint(41, 29),
      inviteeUids: ['banu'],
      duration: const Duration(hours: 1),
      race: true,
    );
    final created = (await db.doc('meetups/$id').get()).data()!;
    expect(created['race'], isTrue);
    expect(created['arrivals'], isEmpty);

    await repo.markArrived(id, 'ali');
    var m = Meetup.fromDoc(await db.doc('meetups/$id').get());
    expect(m.race, isTrue);
    expect(m.arrivals.keys, ['ali']);
    expect(m.arrivedAt('ali'), isNotNull);

    // Normal buluşmada "race" alanı hiç yazılmaz.
    final plain = await repo.create(
      ownerId: 'ali',
      ownerName: 'Ali',
      title: 'Kahve',
      point: const GeoPoint(41, 29),
      inviteeUids: ['banu'],
      duration: const Duration(hours: 1),
    );
    expect((await db.doc('meetups/$plain').get()).data()!.containsKey('race'), isFalse);

    // Eski belge (alanlar yok) ve henüz çözülmemiş sunucu saati (null).
    await db.doc('meetups/old').set({
      'ownerId': 'ali',
      'title': 'Eski',
      'lat': 41,
      'lng': 29,
      'expiresAt': Timestamp.fromDate(now),
      'invitees': ['ali'],
      'participants': {'ali': 'accepted'},
      'progress': <String, dynamic>{},
    });
    m = Meetup.fromDoc(await db.doc('meetups/old').get());
    expect(m.race, isFalse);
    expect(m.arrivals, isEmpty);
    await db.doc('meetups/old').update({'arrivals': {'ali': null}});
    expect(Meetup.fromDoc(await db.doc('meetups/old').get()).arrivals, isEmpty);
  });

  test('fark yazımı saniye hassasiyetinde', () {
    expect(formatGap(const Duration(seconds: 45)), '+45 sn');
    expect(formatGap(const Duration(minutes: 3, seconds: 20)), '+3 dk 20 sn');
    expect(formatGap(const Duration(minutes: 3)), '+3 dk');
    expect(formatGap(const Duration(hours: 1, minutes: 5, seconds: 9)), '+1 sa 5 dk');
    expect(formatGap(const Duration(minutes: 3, seconds: 20), locale: 'en'), '+3 min 20 s');
  });
}
