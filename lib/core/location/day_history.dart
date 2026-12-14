import 'dart:math' as math;

import '../../data/models/my_place.dart';
import '../geo/geo.dart';
import 'upload_policy.dart' show LocationSample;

/// "Bugün" (GELISTIRME_PLANI §5.10, DECISIONS D115): günün rotası ve
/// durakları YALNIZ telefonda. Sunucuya hiçbir şey gitmez; 7 günden eskisi
/// kendiliğinden silinir.
class TrackPoint {
  const TrackPoint(this.time, this.point);

  final DateTime time;
  final GeoPoint point;

  @override
  bool operator ==(Object other) =>
      other is TrackPoint && other.time == time && other.point == point;

  @override
  int get hashCode => Object.hash(time, point);

  @override
  String toString() => 'TrackPoint($time, $point)';
}

/// Uzun süre aynı yerde kalınan bir an: "🏠 Ev 08:10–09:25".
class DayStop {
  const DayStop({required this.start, required this.end, required this.center, this.place});

  final DateTime start;
  final DateTime end;
  final GeoPoint center;

  /// Yerlerimden biriyse (D111).
  final PlaceKind? place;

  Duration get duration => end.difference(start);
}

class DaySummary {
  const DaySummary({required this.points, required this.stops, required this.distanceM});

  final List<TrackPoint> points;
  final List<DayStop> stops;
  final double distanceM;
}

abstract final class DayHistory {
  /// En az bu kadar yer değiştirince...
  static const double stepM = 40;

  /// ...ve önceki kayıttan en az bu kadar sonra yeni nokta. Araçta her
  /// 3 saniyede bir nokta yazılmasın: 100 km'lik yol ≈ 450 nokta.
  static const Duration minGap = Duration(seconds: 15);

  /// Hızlı giderken bekleme yok: köşeler kaybolmasın.
  static const double bigStepM = 500;

  /// Hiç kıpırdamasan da arada bir nokta: duraktaki süre görünsün.
  static const Duration idleEvery = Duration(minutes: 10);

  /// Bundan kötü doğruluktaki örnekler (kapalı alan, ilk sabitleme) çizgiyi
  /// zikzak yapıyordu: alınmaz.
  static const double maxAccuracyM = 100;

  /// Bugün dahil kaç gün tutulur.
  static const int keepDays = 7;

  /// Bir günde en çok bu kadar nokta (en eskisi düşer).
  static const int maxPerDay = 2000;

  /// Bu yarıçapta en az [minStop] kalınca durak sayılır.
  static const double stopRadiusM = 150;
  static const Duration minStop = Duration(minutes: 10);

  /// Bundan hızlı görünen sıçramalar (GPS hatası, uçak) mesafeye eklenmez.
  static const double maxSpeedMps = 70;

  /// [s] kayda girmeli mi? ([last]: bugünün son kaydı.)
  static bool shouldRecord(TrackPoint? last, LocationSample s) {
    if (s.accuracyM > maxAccuracyM) return false;
    if (last == null) return true;
    final gap = s.time.difference(last.time);
    if (gap <= Duration.zero) return false;
    if (gap >= idleEvery) return true;
    final d = haversineMeters(last.point, s.point);
    return d >= bigStepM || (d >= stepM && gap >= minGap);
  }

  /// Yerel tarih: "2026-12-14".
  static String dayKey(DateTime t) {
    final l = t.toLocal();
    String two(int n) => n.toString().padLeft(2, '0');
    return '${l.year.toString().padLeft(4, '0')}-${two(l.month)}-${two(l.day)}';
  }

  /// [dayKey]'in tersi; bozuksa null.
  static DateTime? parseDay(String key) {
    final m = RegExp(r'^(\d{4})-(\d{2})-(\d{2})$').firstMatch(key);
    if (m == null) return null;
    return DateTime(int.parse(m[1]!), int.parse(m[2]!), int.parse(m[3]!));
  }

  /// [day] gününün kaydı artık silinmeli mi? Bugün ve önceki 6 gün kalır.
  static bool expired(String day, DateTime now) {
    final d = parseDay(day);
    if (d == null) return true;
    final today = DateTime(now.year, now.month, now.day);
    return today.difference(d).inDays >= keepDays || d.isAfter(today.add(const Duration(days: 1)));
  }

  /// Sıkı metin: "saniye,enlem,boylam;..." (5 ondalık ≈ 1 m).
  static String encode(List<TrackPoint> points) => points
      .map((p) => '${p.time.millisecondsSinceEpoch ~/ 1000},'
          '${p.point.lat.toStringAsFixed(5)},${p.point.lng.toStringAsFixed(5)}')
      .join(';');

  /// Bozuk parçalar atlanır.
  static List<TrackPoint> decode(String? text) {
    if (text == null || text.isEmpty) return const [];
    final out = <TrackPoint>[];
    for (final part in text.split(';')) {
      final f = part.split(',');
      if (f.length != 3) continue;
      final s = int.tryParse(f[0]);
      final lat = double.tryParse(f[1]);
      final lng = double.tryParse(f[2]);
      if (s == null || lat == null || lng == null) continue;
      if (lat.abs() > 90 || lng.abs() > 180) continue;
      out.add(TrackPoint(DateTime.fromMillisecondsSinceEpoch(s * 1000), GeoPoint(lat, lng)));
    }
    return out;
  }

  /// Günün özeti: duraklar ve yürünen/gidilen yol.
  static DaySummary summarize(List<TrackPoint> points, Map<PlaceKind, GeoPoint> places) {
    var distance = 0.0;
    for (var i = 1; i < points.length; i++) {
      final d = haversineMeters(points[i - 1].point, points[i].point);
      final secs = points[i].time.difference(points[i - 1].time).inMilliseconds / 1000;
      if (secs > 0 && d / secs <= maxSpeedMps) distance += d;
    }
    final stops = <DayStop>[];
    var i = 0;
    while (i < points.length) {
      // İlk noktanın [stopRadiusM] çevresinde kalındıkça büyüt.
      var j = i + 1;
      while (j < points.length && haversineMeters(points[i].point, points[j].point) <= stopRadiusM) {
        j++;
      }
      final stop = _stop(points, i, j, places);
      if (stop != null) {
        stops.add(stop);
        i = j;
      } else {
        i++;
      }
    }
    return DaySummary(points: points, stops: stops, distanceM: distance);
  }

  /// Durağın kenarındaki noktalar merkeze bundan uzaksa (yaklaşırken ya da
  /// ayrılırken geçilen) başlangıç ve bitişe sayılmaz.
  static const double edgeM = 50;

  /// [from, to) aralığı bir durak mı?
  static DayStop? _stop(List<TrackPoint> pts, int from, int to, Map<PlaceKind, GeoPoint> places) {
    if (to - from < 2 || pts[to - 1].time.difference(pts[from].time) < minStop) return null;
    // Kalınan süreyle ağırlıklı merkez: 3 saat oturulan yer, oraya yürürken
    // geçilen birkaç noktadan ağır basar.
    var w = 0.0, lat = 0.0, lng = 0.0;
    for (var k = from; k < to; k++) {
      final next = k + 1 < pts.length ? pts[k + 1].time : pts[k].time;
      final wk = math.max(1.0, next.difference(pts[k].time).inSeconds.toDouble());
      w += wk;
      lat += pts[k].point.lat * wk;
      lng += pts[k].point.lng * wk;
    }
    final center = GeoPoint(lat / w, lng / w);
    var a = from, b = to - 1;
    while (a < b && haversineMeters(pts[a].point, center) > edgeM) {
      a++;
    }
    while (b > a && haversineMeters(pts[b].point, center) > edgeM) {
      b--;
    }
    final start = pts[a].time, end = pts[b].time;
    if (end.difference(start) < minStop) return null;
    return DayStop(start: start, end: end, center: center, place: placeAt(center, places));
  }
}
