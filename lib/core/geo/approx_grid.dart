import 'dart:math' as math;

import 'geo.dart';

/// Yaklaşık konum (GELISTIRME_PLANI §5.9, DECISIONS D110): konum ~1,1 km'lik
/// bir ızgaranın hücre merkezine yuvarlanır. "Yalnız semt" seçilen arkadaş
/// yalnız bu merkezi görür; tam konum telefondan o belgeye hiç yazılmaz.
///
/// Hücreler yaklaşık kare: enlem adımı sabit 0,01°, boylam adımı enleme göre
/// genişler. Sınırda oynayan GPS hücreyi titretip kişinin hangi sınırın
/// yanında olduğunu ele vermesin diye hücre, nokta [marginM] kadar dışarı
/// çıkmadıkça değişmez.
class ApproxGrid {
  ApproxGrid._();

  static const double latStep = 0.01;

  /// Hücre değiştirmek için hücre sınırının bu kadar dışına çıkmak gerekir.
  static const double marginM = 250;

  /// Haritada çizilen dairenin yarıçapı: hücrenin köşesine kadar (~780 m).
  static const double displayRadiusM = 800;

  static const double _mPerDegLat = 111320;

  static double _cos(double lat) => math.max(0.1, math.cos(lat * math.pi / 180));

  static double _lngStep(double cellLat) => latStep / _cos(cellLat);

  static double _round6(double v) => (v * 1e6).roundToDouble() / 1e6;

  /// [p] noktasının düştüğü hücrenin merkezi.
  static GeoPoint cellCenter(GeoPoint p) {
    final i = (p.lat / latStep).floor();
    final lat = ((i + 0.5) * latStep).clamp(-89.995, 89.995);
    final step = _lngStep(lat);
    final j = (p.lng / step).floor();
    final lng = ((j + 0.5) * step).clamp(-180.0, 180.0);
    return GeoPoint(_round6(lat), _round6(lng));
  }

  /// Yeni konumun hücresi: [p] şimdiki hücrenin ([current], bir hücre merkezi)
  /// payıyla genişletilmiş sınırları içindeyse o hücre korunur.
  static GeoPoint next(GeoPoint p, GeoPoint? current) {
    if (current != null && contains(current, p, margin: marginM)) return current;
    return cellCenter(p);
  }

  /// [center] merkezli hücre (ve isteğe bağlı payı) [p] noktasını içeriyor mu.
  static bool contains(GeoPoint center, GeoPoint p, {double margin = 0}) {
    final mLat = margin / _mPerDegLat;
    final mLng = margin / (_mPerDegLat * _cos(center.lat));
    return (p.lat - center.lat).abs() <= latStep / 2 + mLat &&
        (p.lng - center.lng).abs() <= _lngStep(center.lat) / 2 + mLng;
  }
}
