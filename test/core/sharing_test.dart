import 'package:arkada_takip/core/geo/geo.dart';
import 'package:arkada_takip/core/location/sharing_engine.dart';
import 'package:arkada_takip/core/location/upload_policy.dart';
import 'package:flutter_test/flutter_test.dart';

const base = GeoPoint(40.9876, 29.0287);

void main() {
  late DateTime now;
  late List<LocationSample> published;
  late int clears;
  late SharingEngine engine;

  LocationSample at(
    int seconds, {
    double meters = 0,
    double speed = 1.4,
    double accuracy = 0,
    double bearing = 90,
  }) {
    final t = DateTime(2026, 1, 1).add(Duration(seconds: seconds));
    now = t;
    return LocationSample(
      point: offsetPoint(base, bearing, meters),
      time: t,
      speedMps: speed,
      accuracyM: accuracy,
    );
  }

  setUp(() {
    now = DateTime(2026, 1, 1);
    published = [];
    clears = 0;
    engine = SharingEngine(
      publish: (s) async => published.add(s),
      clear: () async => clears++,
      clock: () => now,
    );
  });

  test('ilk örnek hemen yüklenir, sonra aralık/mesafe beklenir', () async {
    expect(await engine.onSample(at(0)), isTrue);
    expect(await engine.onSample(at(3, meters: 5)), isFalse);
    expect(await engine.onSample(at(16, meters: 10)), isTrue); // 15 sn doldu
    expect(await engine.onSample(at(22, meters: 40)), isTrue); // 25 m+ ve 5 sn+
    expect(published.length, 3);
  });

  test('hayalet mod: hiçbir şey yüklenmez ve konum silinir', () async {
    await engine.onSample(at(0));
    await engine.setGhost(true);
    expect(clears, 1);
    for (var i = 1; i < 10; i++) {
      expect(await engine.onSample(at(i * 60, meters: i * 100.0)), isFalse);
    }
    expect(await engine.heartbeat(), isFalse);
    expect(published.length, 1);
    // Kapatınca son konum hemen paylaşılır.
    await engine.setGhost(false);
    expect(published.length, 2);
  });

  test('hareketsizken 10 dakikada bir yüklenir (pil dostu)', () async {
    await engine.onSample(at(0, speed: 0));
    var uploads = 0;
    // 2 dk boyunca + sonrasında her 20 sn bir hareketsiz örnek (10 dk)
    for (var s = 20; s <= 600; s += 20) {
      if (await engine.onSample(at(s, meters: 2, speed: 0))) uploads++;
    }
    expect(engine.isStationary, isTrue);
    // İlk 2 dk'da 15 sn kuralı birkaç yükleme yapar; sonrası 10 dk'da bir.
    expect(uploads, lessThan(12));
    final before = published.length;
    for (var s = 620; s <= 600 + 30 * 60; s += 20) {
      await engine.onSample(at(s, meters: 2, speed: 0));
    }
    expect(published.length - before, 3, reason: '30 dk hareketsiz: 3 yükleme');
    final policy = const UploadPolicy();
    expect(policy.distanceFilterFor(stationary: true),
        greaterThan(policy.distanceFilterFor(stationary: false)));
  });

  test('büyük sıçrama hemen yüklenir', () async {
    await engine.onSample(at(0));
    expect(await engine.onSample(at(2, meters: 500)), isTrue);
  });

  test('heartbeat sadece süre dolunca yükler', () async {
    await engine.onSample(at(0, speed: 0));
    now = now.add(const Duration(minutes: 1));
    expect(await engine.heartbeat(), isFalse);
    now = now.add(const Duration(minutes: 5));
    expect(await engine.heartbeat(), isFalse);
    now = now.add(const Duration(minutes: 4));
    expect(await engine.heartbeat(), isTrue);
    expect(published.last.time, now);
    // Konum 15 dk'da soluklaşır; kalp atışı ondan önce yeniler.
    expect(const UploadPolicy().stationaryInterval, lessThan(const Duration(minutes: 15)));
  });

  test('bina içinde GPS sapması (±60 m) "yürüyor" sayılmaz', () async {
    await engine.onSample(at(0, speed: 0, accuracy: 45));
    // Masada duran telefon: konum 20 sn'de bir 0–60 m arası rastgele oynuyor.
    const jitter = <double>[40, 10, 55, 25, 60, 5, 35, 50, 15, 45];
    for (var i = 1; i <= 90; i++) {
      await engine.onSample(at(
        i * 20,
        meters: jitter[i % jitter.length],
        bearing: (i * 73 % 360).toDouble(),
        speed: 0,
        accuracy: 45 + jitter[i % jitter.length] / 4,
      ));
    }
    expect(engine.isStationary, isTrue);
    // 30 dk: ilk 2 dk'da birkaç + sonra 10 dk'da bir. Eskiden ~120 yükleme.
    expect(published.length, lessThanOrEqualTo(12));
  });

  test('doğruluk iyiyse 40 m gitmek hareketsizliği bozar; kötü doğruluk yürüyüşü gizlemez',
      () async {
    const policy = UploadPolicy();
    LocationSample s(double meters, double accuracy) => LocationSample(
          point: offsetPoint(base, 0, meters),
          time: DateTime(2026),
          accuracyM: accuracy,
        );
    expect(policy.stationaryRadiusFor(s(0, 5), s(40, 5)), 30);
    expect(policy.stationaryRadiusFor(s(0, 5), s(40, 50)), 55);
    expect(policy.stationaryRadiusFor(s(0, 900), s(40, 5)), 100);

    final since = DateTime(2025);
    // İyi GPS: 40 m gerçek hareket.
    expect(
      policy.updateStationarySince(sample: s(40, 5), anchor: s(0, 5), stationarySince: since),
      isNull,
    );
    // Kötü doğruluk: 40 m sapma sayılır, hareketsizlik sürer.
    expect(
      policy.updateStationarySince(sample: s(40, 25), anchor: s(0, 25), stationarySince: since),
      since,
    );
    // Çok kötü doğrulukta bile 150 m gitmek hareket sayılır (üst sınır 100 m).
    expect(
      policy.updateStationarySince(sample: s(150, 900), anchor: s(0, 900), stationarySince: since),
      isNull,
    );
  });
}
