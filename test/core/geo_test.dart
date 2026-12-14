import 'package:arkada/core/geo/geo.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  const kadikoy = GeoPoint(40.9876, 29.0287);
  const besiktas = GeoPoint(41.0422, 29.0067);

  test('haversine Kadıköy–Beşiktaş ~6.4 km', () {
    final d = haversineMeters(kadikoy, besiktas);
    expect(d, greaterThan(6000));
    expect(d, lessThan(6600));
  });

  test('offsetPoint ve bearing tutarlı', () {
    final p = offsetPoint(kadikoy, 90, 1000);
    expect(haversineMeters(kadikoy, p), closeTo(1000, 1));
    expect(bearingDegrees(kadikoy, p), closeTo(90, 1));
  });

  test('distanceToPolyline', () {
    final a = offsetPoint(kadikoy, 90, 0);
    final b = offsetPoint(kadikoy, 90, 1000);
    final p = offsetPoint(offsetPoint(kadikoy, 90, 500), 0, 100);
    expect(distanceToPolylineMeters(p, [a, b]), closeTo(100, 3));
  });

  test('formatDistance / formatDuration TR & EN', () {
    expect(formatDistance(850), '850 m');
    // Yuvarlanınca 1000 olan: "1000 m" değil.
    expect(formatDistance(999.6), '1,0 km');
    expect(formatDistance(999.4), '999 m');
    expect(formatDistance(1234), '1,2 km');
    expect(formatDistance(1234, locale: 'en'), '1.2 km');
    expect(formatDistance(15200), '15 km');
    expect(formatDuration(30), '30 sn');
    expect(formatDuration(12 * 60), '12 dk');
    expect(formatDuration(65 * 60), '1 sa 5 dk');
    expect(formatDuration(65 * 60, locale: 'en'), '1 h 5 min');
  });
}
