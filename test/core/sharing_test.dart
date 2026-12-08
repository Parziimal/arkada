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

  LocationSample at(int seconds, {double meters = 0, double speed = 1.4}) {
    final t = DateTime(2026, 1, 1).add(Duration(seconds: seconds));
    now = t;
    return LocationSample(
      point: offsetPoint(base, 90, meters),
      time: t,
      speedMps: speed,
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

  test('hareketsizken 5 dakikada bir yüklenir (pil dostu)', () async {
    await engine.onSample(at(0, speed: 0));
    var uploads = 0;
    // 2 dk boyunca + sonrasında her 20 sn bir hareketsiz örnek (10 dk)
    for (var s = 20; s <= 600; s += 20) {
      if (await engine.onSample(at(s, meters: 2, speed: 0))) uploads++;
    }
    expect(engine.isStationary, isTrue);
    // İlk 2 dk'da 15 sn kuralı birkaç yükleme yapar; sonrası 5 dk'da bir.
    expect(uploads, lessThan(12));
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
    expect(await engine.heartbeat(), isTrue);
    expect(published.last.time, now);
  });
}
