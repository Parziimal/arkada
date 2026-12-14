import 'dart:math' as math;

import 'geo.dart';

/// Haritada üst üste binen arkadaş avatarlarını toplar (§4.6, D123).
///
/// Hesap ekran uzayında: MapLibre'nin dünyası zoom 0'da 512 dp genişliğinde
/// ve her zoom adımında iki katına çıkar. Avatar haritada ~32 dp; merkezleri
/// [thresholdDp]'den yakın olan iki avatar birbirini büyük ölçüde örter.
class AvatarClusters {
  AvatarClusters._();

  /// İki avatarın merkezleri bu kadar dp'den yakınsa birleşir.
  static const thresholdDp = 28.0;

  /// Bir kümeye dokununca kameranın en fazla yaklaşacağı düzey. Burada da
  /// ayrılmayanlar "aynı yerde" sayılır: kamera yaklaşmaz, liste açılır.
  static const maxZoom = 18.0;

  /// [p]'nin [zoom]'daki dünya koordinatı (dp).
  static math.Point<double> project(GeoPoint p, double zoom) {
    final w = 512 * math.pow(2, zoom).toDouble();
    final x = (p.lng + 180) / 360 * w;
    final s = math.sin(p.lat.clamp(-85.05, 85.05) * math.pi / 180);
    final y = (0.5 - math.log((1 + s) / (1 - s)) / (4 * math.pi)) * w;
    return math.Point(x, y);
  }

  /// Kümeler: önder uid → üyeler (önder başta). Tek kişilik gruplar dönmez.
  ///
  /// [order] önceliğe göre sıralı gelir: sıradaki, henüz bir kümeye girmemiş
  /// kişi önder olur ve ona [threshold]'dan yakın, kümesiz herkesi alır.
  /// Önder sabit kaldığı sürece küme ekranda yerinden oynamaz.
  static Map<String, List<String>> compute(
    List<({String uid, GeoPoint point})> order,
    double zoom, {
    double threshold = thresholdDp,
  }) {
    final pts = [for (final o in order) project(o.point, zoom)];
    final taken = List<bool>.filled(order.length, false);
    final out = <String, List<String>>{};
    for (var i = 0; i < order.length; i++) {
      if (taken[i]) continue;
      taken[i] = true;
      final members = [order[i].uid];
      for (var j = i + 1; j < order.length; j++) {
        if (taken[j]) continue;
        if (pts[i].distanceTo(pts[j]) < threshold) {
          taken[j] = true;
          members.add(order[j].uid);
        }
      }
      if (members.length > 1) out[order[i].uid] = members;
    }
    return out;
  }

  /// Kümeye dokununca kameranın gideceği zoom; null: [maxZoom]'da da
  /// ayrılmıyorlar (aynı yerdeler), liste gösterilmeli.
  ///
  /// Hedef: herkes birbirinden ayrılsın (en yakın iki kişi arasında 1,2
  /// eşik), ama küme ekranın [fitDp]'lik bölümüne sığsın ve [maxZoom]'u
  /// geçmesin. En az bir zoom adımı yaklaşılır.
  static double? expansionZoom(
    List<GeoPoint> points,
    double zoom, {
    required double fitDp,
    double threshold = thresholdDp,
  }) {
    if (points.length < 2 || zoom >= maxZoom - 0.01) return null;
    final pts = [for (final p in points) project(p, zoom)];
    var minD = double.infinity, maxD = 0.0;
    for (var i = 0; i < pts.length; i++) {
      for (var j = i + 1; j < pts.length; j++) {
        final d = pts[i].distanceTo(pts[j]);
        minD = math.min(minD, d);
        maxD = math.max(maxD, d);
      }
    }
    double log2(double x) => math.log(x) / math.ln2;
    // En uzak iki kişi en yakın düzeyde bile tek avatarın içindeyse ayırmanın
    // yolu yok.
    if (maxD <= 0 || maxD * math.pow(2, maxZoom - zoom) < threshold) return null;
    final all = minD > 0 ? zoom + log2(threshold * 1.2 / minD) : double.infinity;
    final fit = zoom + log2(fitDp / maxD);
    final z = math.min(math.min(all, fit), maxZoom);
    return math.min(maxZoom, math.max(z, zoom + 1));
  }

  /// Noktaların ortası (küçük alanlar için düz ortalama yeterli).
  static GeoPoint center(List<GeoPoint> points) {
    var lat = 0.0, lng = 0.0;
    for (final p in points) {
      lat += p.lat;
      lng += p.lng;
    }
    return GeoPoint(lat / points.length, lng / points.length);
  }
}
