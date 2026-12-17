import 'dart:async';
import 'dart:io';
import 'dart:math' as math;

import 'package:maplibre_gl/maplibre_gl.dart' as ml;

import '../geo/geo.dart';

/// İndirilmiş bir harita bölgesi (D151).
class OfflineArea {
  const OfflineArea({
    required this.id,
    required this.name,
    required this.savedAt,
    required this.bytes,
    required this.complete,
  });

  final int id;
  final String name;
  final DateTime savedAt;
  final int bytes;
  final bool complete;
}

/// Çevrimdışı harita bölgeleri (GELISTIRME_PLANI §8, D151): MapLibre'nin kendi
/// çevrimdışı veritabanı. İndirilen karolar, internet yokken aynı adresten
/// istendiğinde oradan okunur; haritanın stili uygulamanın içinde üretildiği
/// için ek bir şey gerekmez.
abstract class OfflineMaps {
  Future<List<OfflineArea>> list();

  /// [center] çevresinde [radiusM] yarıçaplı kareyi indirir; [onProgress]
  /// 0–1 arası. Hata olursa fırlatır.
  Future<OfflineArea> download({
    required GeoPoint center,
    required double radiusM,
    required String name,
    required String styleJson,
    void Function(double progress)? onProgress,
  });

  Future<void> delete(int id);
}

/// İndirilecek en büyük yakınlaştırma: OpenFreeMap vektör karoları z14'e kadar
/// (daha yakını aynı karonun büyütülmesi).
const offlineMaxZoom = 14.0;
const offlineMinZoom = 8.0;

/// Bölgenin karo sayısı (z8–14). Boyut tahmini için.
int offlineTileCount(GeoPoint center, double radiusM) {
  final sw = offsetMeters(center, -radiusM, -radiusM);
  final ne = offsetMeters(center, radiusM, radiusM);
  var total = 0;
  for (var z = offlineMinZoom.toInt(); z <= offlineMaxZoom.toInt(); z++) {
    final n = 1 << z;
    int x(double lng) => ((lng + 180) / 360 * n).floor();
    int y(double lat) {
      final r = lat * math.pi / 180;
      return ((1 - math.log(math.tan(r) + 1 / math.cos(r)) / math.pi) / 2 * n).floor();
    }

    total += (x(ne.lng) - x(sw.lng) + 1) * (y(sw.lat) - y(ne.lat) + 1);
  }
  return total;
}

/// Tahmini boyut (MB): şehir içi vektör karo ortalama ~150 KB, yazı tipleri ~3 MB.
int offlineEstimateMb(GeoPoint center, double radiusM) =>
    (offlineTileCount(center, radiusM) * 0.15 + 3).ceil();

class MapLibreOfflineMaps implements OfflineMaps {
  const MapLibreOfflineMaps();

  static const _nameKey = 'name';
  static const _savedKey = 'savedAt';

  @override
  Future<List<OfflineArea>> list() async {
    final regions = await ml.getListOfRegions();
    return [
      for (final r in regions) await _area(r),
    ]..sort((a, b) => b.savedAt.compareTo(a.savedAt));
  }

  Future<OfflineArea> _area(ml.OfflineRegion r) async {
    var bytes = 0;
    var complete = false;
    try {
      final s = await ml.getOfflineRegionStatus(r.id);
      bytes = s.completedResourceSize;
      complete = s.isComplete;
    } catch (_) {}
    return OfflineArea(
      id: r.id,
      name: r.metadata[_nameKey] as String? ?? '—',
      savedAt: DateTime.fromMillisecondsSinceEpoch(
          (r.metadata[_savedKey] as num?)?.toInt() ?? 0),
      bytes: bytes,
      complete: complete,
    );
  }

  /// OpenFreeMap'in kendi stili: aynı karo kaynağı (`/planet`) ve aynı yazı
  /// tipleri (Noto Sans Regular/Italic/Bold), yani aynı adresler indirilir.
  static const openFreeMapStyle = 'https://tiles.openfreemap.org/styles/liberty';

  /// Bölge tanımı bir stil adresi ister. Android'deki MapLibre `file://`
  /// adresini indirme sırasında açamıyor ("Unable to parse resourceUrl", CI
  /// #69): orada karoları aynı adresten isteyen OpenFreeMap stili verilir.
  /// iOS'ta uygulamanın ürettiği stil dosya olarak yazılıp verilir.
  Future<String> _styleUrl(String styleJson) async {
    if (Platform.isAndroid && styleJson.contains('tiles.openfreemap.org/planet')) {
      return openFreeMapStyle;
    }
    final db = await ml.getOfflineDatabasePath();
    final dir = db == null ? Directory.systemTemp : File(db).parent;
    final file = File('${dir.path}/arkada_offline_style.json');
    await file.writeAsString(styleJson);
    return Uri.file(file.path).toString();
  }

  @override
  Future<OfflineArea> download({
    required GeoPoint center,
    required double radiusM,
    required String name,
    required String styleJson,
    void Function(double progress)? onProgress,
  }) async {
    final sw = offsetMeters(center, -radiusM, -radiusM);
    final ne = offsetMeters(center, radiusM, radiusM);
    final now = DateTime.now();
    // Bitiş olayla gelir (Success/Error); çağrının kendisi bölge oluşunca döner.
    final done = Completer<void>();
    final region = await ml.downloadOfflineRegion(
      ml.OfflineRegionDefinition(
        bounds: ml.LatLngBounds(
          southwest: ml.LatLng(sw.lat, sw.lng),
          northeast: ml.LatLng(ne.lat, ne.lng),
        ),
        mapStyleUrl: await _styleUrl(styleJson),
        minZoom: offlineMinZoom,
        maxZoom: offlineMaxZoom,
      ),
      metadata: {_nameKey: name, _savedKey: now.millisecondsSinceEpoch},
      onEvent: (e) {
        // İlerleme yüzde (0–100).
        if (e is ml.InProgress) onProgress?.call((e.progress / 100).clamp(0.0, 1.0));
        if (e is ml.Success && !done.isCompleted) done.complete();
        if (e is ml.Error && !done.isCompleted) done.completeError(e.cause);
      },
    );
    try {
      await done.future;
    } catch (_) {
      // Yarım kalan bölge yer kaplamasın.
      await ml.deleteOfflineRegion(region.id).catchError((_) {});
      rethrow;
    }
    return _area(region);
  }

  @override
  Future<void> delete(int id) => ml.deleteOfflineRegion(id);
}
