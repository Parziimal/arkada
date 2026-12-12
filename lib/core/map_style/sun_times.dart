import 'dart:math' as math;

// Güneşin doğuş ve batış saatleri: cihazda, ağsız (GELISTIRME_PLANI §4.5,
// DECISIONS D87). Wikipedia "Sunrise equation" (NOAA'nın basitleştirilmiş
// hâli); gerçek saatlerden birkaç dakika sapar, otomatik gece teması için
// yeterli.

const _j2000 = 2451545.0;

double _rad(double d) => d * math.pi / 180;
double _deg(double r) => r * 180 / math.pi;

/// [day]'in UTC takvim gününde doğuş ve batış (UTC). Güneş hiç doğmuyorsa
/// ya da hiç batmıyorsa `(null, alwaysDown)` döner.
({DateTime? rise, DateTime? set, bool alwaysDown}) sunTimes(
  DateTime day,
  double lat,
  double lng,
) {
  // Günün başı (00:00 UTC): n, J2000'den bu yana tam gün sayısı olur.
  final start = DateTime.utc(day.year, day.month, day.day);
  final jd = start.millisecondsSinceEpoch / 86400000.0 + 2440587.5;
  final n = (jd - _j2000 + 0.0008).ceilToDouble();
  final jStar = n - lng / 360;
  final m = (357.5291 + 0.98560028 * jStar) % 360;
  final mr = _rad(m);
  final c = 1.9148 * math.sin(mr) + 0.02 * math.sin(2 * mr) + 0.0003 * math.sin(3 * mr);
  final lambda = (m + c + 180 + 102.9372) % 360;
  final lr = _rad(lambda);
  final transit = _j2000 + jStar + 0.0053 * math.sin(mr) - 0.0069 * math.sin(2 * lr);
  final sinDec = math.sin(lr) * math.sin(_rad(23.4397));
  final cosDec = math.cos(math.asin(sinDec));
  final phi = _rad(lat);
  final cosW = (math.sin(_rad(-0.833)) - math.sin(phi) * sinDec) / (math.cos(phi) * cosDec);
  if (cosW > 1) return (rise: null, set: null, alwaysDown: true);
  if (cosW < -1) return (rise: null, set: null, alwaysDown: false);
  final w = _deg(math.acos(cosW));
  DateTime toUtc(double j) => DateTime.fromMillisecondsSinceEpoch(
        ((j - 2440587.5) * 86400000).round(),
        isUtc: true,
      );
  return (rise: toUtc(transit - w / 360), set: toUtc(transit + w / 360), alwaysDown: false);
}

/// Otomatik gece: batıştan [delay] sonra gece, doğuştan [delay] sonra gündüz
/// (plan: 30 dk). [next]: durumun değişeceği ilk an (zamanlayıcı için).
({bool night, DateTime next}) nightState(
  DateTime now,
  double lat,
  double lng, {
  Duration delay = const Duration(minutes: 30),
}) {
  final t = now.toUtc();
  final day = DateTime.utc(t.year, t.month, t.day);
  // Gündüz aralıkları [doğuş+gecikme, batış+gecikme): komşu günler de, çünkü
  // uzak boylamlarda yerel gün UTC gününe denk gelmiyor.
  final spans = <(DateTime, DateTime)>[];
  final edges = <DateTime>[];
  var anyAlwaysDown = false;
  var anyAlwaysUp = false;
  for (var k = -1; k <= 2; k++) {
    final s = sunTimes(day.add(Duration(days: k)), lat, lng);
    if (s.rise == null || s.set == null) {
      if (k == 0) s.alwaysDown ? anyAlwaysDown = true : anyAlwaysUp = true;
      continue;
    }
    final a = s.rise!.add(delay), b = s.set!.add(delay);
    spans.add((a, b));
    edges..add(a)..add(b);
  }
  final fallback = t.add(const Duration(hours: 6));
  if (spans.isEmpty) return (night: anyAlwaysDown && !anyAlwaysUp, next: fallback);
  final day0 = spans.any((s) => !t.isBefore(s.$1) && t.isBefore(s.$2));
  final later = edges.where((e) => e.isAfter(t)).toList()..sort();
  return (night: !day0, next: later.isEmpty ? fallback : later.first);
}
