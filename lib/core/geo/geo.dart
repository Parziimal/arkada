import 'dart:math' as math;

/// Harita kütüphanesinden bağımsız basit koordinat tipi (test edilebilirlik için).
class GeoPoint {
  const GeoPoint(this.lat, this.lng);

  final double lat;
  final double lng;

  @override
  bool operator ==(Object other) =>
      other is GeoPoint && other.lat == lat && other.lng == lng;

  @override
  int get hashCode => Object.hash(lat, lng);

  @override
  String toString() => 'GeoPoint($lat, $lng)';
}

const double _earthRadiusM = 6371000;

double _rad(double deg) => deg * math.pi / 180;

/// İki nokta arası büyük daire mesafesi (metre).
double haversineMeters(GeoPoint a, GeoPoint b) {
  final dLat = _rad(b.lat - a.lat);
  final dLng = _rad(b.lng - a.lng);
  final h = math.pow(math.sin(dLat / 2), 2) +
      math.cos(_rad(a.lat)) *
          math.cos(_rad(b.lat)) *
          math.pow(math.sin(dLng / 2), 2);
  return 2 * _earthRadiusM * math.asin(math.min(1, math.sqrt(h)));
}

/// Bir çizginin toplam uzunluğu (metre).
double polylineLengthMeters(List<GeoPoint> points) {
  var total = 0.0;
  for (var i = 1; i < points.length; i++) {
    total += haversineMeters(points[i - 1], points[i]);
  }
  return total;
}

/// a noktasından b'ye kerteriz (derece, 0 = kuzey).
double bearingDegrees(GeoPoint a, GeoPoint b) {
  final y = math.sin(_rad(b.lng - a.lng)) * math.cos(_rad(b.lat));
  final x = math.cos(_rad(a.lat)) * math.sin(_rad(b.lat)) -
      math.sin(_rad(a.lat)) *
          math.cos(_rad(b.lat)) *
          math.cos(_rad(b.lng - a.lng));
  return (math.atan2(y, x) * 180 / math.pi + 360) % 360;
}

/// Belirli bir noktadan, kerteriz yönünde [meters] kadar ilerlenmiş nokta.
GeoPoint offsetPoint(GeoPoint origin, double bearingDeg, double meters) {
  final d = meters / _earthRadiusM;
  final br = _rad(bearingDeg);
  final lat1 = _rad(origin.lat);
  final lng1 = _rad(origin.lng);
  final lat2 = math.asin(
    math.sin(lat1) * math.cos(d) + math.cos(lat1) * math.sin(d) * math.cos(br),
  );
  final lng2 = lng1 +
      math.atan2(
        math.sin(br) * math.sin(d) * math.cos(lat1),
        math.cos(d) - math.sin(lat1) * math.sin(lat2),
      );
  return GeoPoint(lat2 * 180 / math.pi, lng2 * 180 / math.pi);
}

/// Bir noktanın çizgiye en yakın uzaklığı (metre, yaklaşık; kısa mesafeler için).
double distanceToPolylineMeters(GeoPoint p, List<GeoPoint> line) {
  if (line.isEmpty) return double.infinity;
  if (line.length == 1) return haversineMeters(p, line.first);
  var best = double.infinity;
  final cosLat = math.cos(_rad(p.lat));
  // Yerel düzlemsel yaklaşım (metre cinsinden x/y).
  (double, double) xy(GeoPoint g) => (
        _rad(g.lng - p.lng) * _earthRadiusM * cosLat,
        _rad(g.lat - p.lat) * _earthRadiusM,
      );
  for (var i = 1; i < line.length; i++) {
    final (ax, ay) = xy(line[i - 1]);
    final (bx, by) = xy(line[i]);
    final dx = bx - ax;
    final dy = by - ay;
    final len2 = dx * dx + dy * dy;
    var t = len2 == 0 ? 0.0 : -(ax * dx + ay * dy) / len2;
    t = t.clamp(0.0, 1.0);
    final cx = ax + t * dx;
    final cy = ay + t * dy;
    best = math.min(best, math.sqrt(cx * cx + cy * cy));
  }
  return best;
}

/// Mesafeyi okunur hale getirir: 850 m, 1,2 km.
String formatDistance(double meters, {String locale = 'tr'}) {
  if (meters < 1000) return '${meters.round()} m';
  final km = meters / 1000;
  final text = km >= 10 ? km.round().toString() : km.toStringAsFixed(1);
  return '${locale.startsWith('tr') ? text.replaceAll('.', ',') : text} km';
}

/// Süreyi okunur hale getirir: 45 sn, 12 dk, 1 sa 5 dk.
String formatDuration(double seconds, {String locale = 'tr'}) {
  final tr = locale.startsWith('tr');
  final s = seconds.round();
  if (s < 60) return tr ? '$s sn' : '$s s';
  final minutes = (s / 60).round();
  if (minutes < 60) return tr ? '$minutes dk' : '$minutes min';
  final h = minutes ~/ 60;
  final m = minutes % 60;
  if (m == 0) return tr ? '$h sa' : '$h h';
  return tr ? '$h sa $m dk' : '$h h $m min';
}

/// Merkeze göre doğu/kuzey metre ofsetiyle nokta.
GeoPoint offsetMeters(GeoPoint center, double east, double north) {
  const r = 6371000.0;
  final dLat = north / r * 180 / math.pi;
  final dLng = east / (r * math.cos(center.lat * math.pi / 180)) * 180 / math.pi;
  return GeoPoint(center.lat + dLat, center.lng + dLng);
}
