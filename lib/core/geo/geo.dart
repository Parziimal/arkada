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

/// Kerterizin 8 yönlü pusula karşılığı: `n`, `ne`, `e`, `se`, `s`, `sw`, `w`,
/// `nw` (çeviri dosyasındaki `compassDir` seçimine verilir).
String compassPoint(double bearingDeg) {
  const points = ['n', 'ne', 'e', 'se', 's', 'sw', 'w', 'nw'];
  return points[(((bearingDeg % 360) + 360 + 22.5) % 360 ~/ 45)];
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

/// [p]'nin çizgi üzerindeki izdüşümüne kadar çizgi boyunca kaç metre
/// gidildiği (en yakın parçaya göre; yaklaşık, kısa mesafeler için).
double alongPolylineMeters(GeoPoint p, List<GeoPoint> line) {
  if (line.length < 2) return 0;
  final cosLat = math.cos(_rad(p.lat));
  (double, double) xy(GeoPoint g) => (
        _rad(g.lng - p.lng) * _earthRadiusM * cosLat,
        _rad(g.lat - p.lat) * _earthRadiusM,
      );
  var best = double.infinity;
  var along = 0.0;
  var travelled = 0.0;
  for (var i = 1; i < line.length; i++) {
    final (ax, ay) = xy(line[i - 1]);
    final (bx, by) = xy(line[i]);
    final dx = bx - ax;
    final dy = by - ay;
    final len2 = dx * dx + dy * dy;
    final len = math.sqrt(len2);
    var t = len2 == 0 ? 0.0 : -(ax * dx + ay * dy) / len2;
    t = t.clamp(0.0, 1.0);
    final cx = ax + t * dx;
    final cy = ay + t * dy;
    final d = math.sqrt(cx * cx + cy * cy);
    if (d < best) {
      best = d;
      along = travelled + t * len;
    }
    travelled += len;
  }
  return along;
}

/// Çizgi boyunca baştan [meters] metre ilerideki nokta (çizgi bitince son
/// nokta). Canlı navigasyonda kamera yönü için (D147).
GeoPoint pointAlongPolyline(List<GeoPoint> line, double meters) {
  if (line.isEmpty) throw ArgumentError('boş çizgi');
  if (meters <= 0 || line.length == 1) return line.first;
  var left = meters;
  for (var i = 1; i < line.length; i++) {
    final seg = haversineMeters(line[i - 1], line[i]);
    if (seg >= left && seg > 0) {
      final t = left / seg;
      return GeoPoint(
        line[i - 1].lat + (line[i].lat - line[i - 1].lat) * t,
        line[i - 1].lng + (line[i].lng - line[i - 1].lng) * t,
      );
    }
    left -= seg;
  }
  return line.last;
}

/// Mesafeyi okunur hale getirir: 850 m, 1,2 km.
String formatDistance(double meters, {String locale = 'tr'}) {
  // 999,6 m "1000 m" değil "1,0 km" yazılsın.
  if (meters.round() < 1000) return '${meters.round()} m';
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

/// Varış farkı (saniye hassasiyetinde; yarış modu, D67): +45 sn,
/// +3 dk 20 sn, +1 sa 5 dk.
String formatGap(Duration gap, {String locale = 'tr'}) {
  final tr = locale.startsWith('tr');
  final s = gap.inSeconds;
  if (s < 60) return tr ? '+$s sn' : '+$s s';
  final m = s ~/ 60;
  final rs = s % 60;
  if (m < 60) {
    if (rs == 0) return tr ? '+$m dk' : '+$m min';
    return tr ? '+$m dk $rs sn' : '+$m min $rs s';
  }
  final h = m ~/ 60;
  final rm = m % 60;
  if (rm == 0) return tr ? '+$h sa' : '+$h h';
  return tr ? '+$h sa $rm dk' : '+$h h $rm min';
}

/// Merkeze göre doğu/kuzey metre ofsetiyle nokta.
GeoPoint offsetMeters(GeoPoint center, double east, double north) {
  const r = 6371000.0;
  final dLat = north / r * 180 / math.pi;
  final dLng = east / (r * math.cos(center.lat * math.pi / 180)) * 180 / math.pi;
  return GeoPoint(center.lat + dLat, center.lng + dLng);
}

/// Bir dikdörtgen bölge (güney-batı / kuzey-doğu köşeleri, derece).
class GeoBounds {
  const GeoBounds(this.south, this.west, this.north, this.east);

  /// [center] çevresinde, her yöne [meters] uzanan kare.
  factory GeoBounds.around(GeoPoint center, double meters) {
    final sw = offsetMeters(center, -meters, -meters);
    final ne = offsetMeters(center, meters, meters);
    return GeoBounds(sw.lat, sw.lng, ne.lat, ne.lng);
  }

  final double south;
  final double west;
  final double north;
  final double east;

  GeoPoint get center => GeoPoint((south + north) / 2, (west + east) / 2);

  bool contains(GeoPoint p) =>
      p.lat >= south && p.lat <= north && p.lng >= west && p.lng <= east;

  /// [focus] çevresinde, en yakın kenara kadar uzanan kare. Eğik haritada
  /// görünen bölge ufka doğru uzar ve ortası kameranın baktığı yerden
  /// kayar; arama kullanıcının asıl baktığı yerde kalsın diye (D56).
  GeoBounds focusedOn(GeoPoint focus, {double minMeters = 750, double maxMeters = 6000}) {
    final c = contains(focus) ? focus : center;
    final edges = [
      haversineMeters(c, GeoPoint(south, c.lng)),
      haversineMeters(c, GeoPoint(north, c.lng)),
      haversineMeters(c, GeoPoint(c.lat, west)),
      haversineMeters(c, GeoPoint(c.lat, east)),
    ];
    final r = edges.reduce(math.min).clamp(minMeters, maxMeters).toDouble();
    return GeoBounds.around(c, r);
  }

  /// Kenar uzunlukları en az [minMeters], en çok [maxMeters] olacak biçimde
  /// merkez korunarak daraltılır/genişletilir (uzaktan bakılan haritada
  /// bütün şehri, çok yakından bakılanda tek sokağı aramamak için).
  GeoBounds clampSize({double minMeters = 1500, double maxMeters = 12000}) {
    final c = center;
    final h = haversineMeters(GeoPoint(south, c.lng), GeoPoint(north, c.lng));
    final w = haversineMeters(GeoPoint(c.lat, west), GeoPoint(c.lat, east));
    if (h >= minMeters && h <= maxMeters && w >= minMeters && w <= maxMeters) {
      return this;
    }
    final hh = h.clamp(minMeters, maxMeters) / 2;
    final hw = w.clamp(minMeters, maxMeters) / 2;
    final sw = offsetMeters(c, -hw, -hh);
    final ne = offsetMeters(c, hw, hh);
    return GeoBounds(sw.lat, sw.lng, ne.lat, ne.lng);
  }

  /// Dışarıya doğru [decimals] ondalığa yuvarlanmış hali (servise giden
  /// bölge tam ekran sınırını değil, biraz daha geniş kaba bir alanı söyler).
  GeoBounds coarse({int decimals = 3}) {
    final f = math.pow(10, decimals).toDouble();
    return GeoBounds(
      (south * f).floorToDouble() / f,
      (west * f).floorToDouble() / f,
      (north * f).ceilToDouble() / f,
      (east * f).ceilToDouble() / f,
    );
  }

  @override
  bool operator ==(Object other) =>
      other is GeoBounds &&
      other.south == south &&
      other.west == west &&
      other.north == north &&
      other.east == east;

  @override
  int get hashCode => Object.hash(south, west, north, east);

  @override
  String toString() => 'GeoBounds($south, $west, $north, $east)';
}

/// Bir noktayı dış servise göndermeden önce kabalaştırır: 2 ondalık ≈ 1,1 km.
/// Sonuçları yakından uzağa sıralamak telefonda, tam konumla yapılır (D51).
GeoPoint coarsePoint(GeoPoint p, {int decimals = 2}) {
  final f = math.pow(10, decimals).toDouble();
  return GeoPoint((p.lat * f).roundToDouble() / f, (p.lng * f).roundToDouble() / f);
}
