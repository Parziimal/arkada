import 'package:url_launcher/url_launcher.dart';

import '../geo/geo.dart';

/// Google Maps'e devretme (DECISIONS D52).
///
/// Toplu taşıma tarifi (metro, Marmaray, otobüs, vapur) uygulama içinde yok:
/// Google'ın rota verisi Google dışı bir haritada gösterilemez ve ücretli; açık
/// kaynak servis (Transitous) İstanbul'da yalnız İETT otobüslerini biliyor.
/// "Maps URLs" ücretsizdir ve Google'ın kurallarına uygundur: tarif Google
/// Maps uygulamasında (yoksa tarayıcıda) açılır.
class ExternalMaps {
  const ExternalMaps._();

  static String _ll(GeoPoint p) =>
      '${p.lat.toStringAsFixed(6)},${p.lng.toStringAsFixed(6)}';

  /// Yol tarifi. [travelMode]: `transit` | `walking` | `driving` | `bicycling`.
  static Uri directions({
    GeoPoint? origin,
    required GeoPoint destination,
    String travelMode = 'transit',
  }) =>
      Uri.https('www.google.com', '/maps/dir/', {
        'api': '1',
        if (origin != null) 'origin': _ll(origin),
        'destination': _ll(destination),
        'travelmode': travelMode,
      });

  /// Bir noktayı Google Maps'te göster (yorumlar, çalışma saatleri için).
  /// Ad değil koordinat gönderilir: aynı adlı başka şube açılmasın.
  static Uri place(GeoPoint point) => Uri.https('www.google.com', '/maps/search/', {
        'api': '1',
        'query': _ll(point),
      });

  /// Dış uygulamada açar; açılamazsa false.
  static Future<bool> open(Uri uri) async {
    try {
      return await launchUrl(uri, mode: LaunchMode.externalApplication);
    } catch (_) {
      return false;
    }
  }
}
