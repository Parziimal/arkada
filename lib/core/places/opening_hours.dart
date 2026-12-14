/// OSM `opening_hours` değerinin sık kullanılan alt kümesi (DECISIONS D120).
///
/// Desteklenen: `24/7`; `;` ile ayrılmış kurallar; gün listeleri (`Mo-Fr`,
/// `Sa,Su`, `Fr-Mo`); saat aralıkları (`08:00-12:00,13:00-22:00`), gece
/// yarısını aşan (`18:00-02:00`); `off` / `closed`. Gün yazılmamış kural her
/// güne uyar; sonraki kural önceki kuralın günlerini ezer (OSM kuralı).
/// Tatil (`PH`, `SH`) öğeleri yok sayılır. Ay, hafta, gün doğumu gibi
/// desteklenmeyen bir şey görünce `null`: yanlış "açık" yazmaktansa hiç yazma.
class OpeningHours {
  OpeningHours._(this._spans);

  static const _dayNames = ['mo', 'tu', 'we', 'th', 'fr', 'sa', 'su'];
  static const _day = 24 * 60;
  static const _week = 7 * _day;

  /// Açık aralıklar, haftanın dakikası (Pazartesi 00:00 = 0) cinsinden,
  /// sıralı ve birleştirilmiş; haftayı aşan kısım iki hafta boyunca açılmış.
  final List<(int, int)> _spans;

  static OpeningHours? parse(String? raw) {
    final text = raw?.trim() ?? '';
    if (text.isEmpty) return null;
    final perDay = List<List<(int, int)>>.generate(7, (_) => []);
    // Boşlukları sadeleştir: "Mo - Fr" → "Mo-Fr", "08:00 - 12:00" → "08:00-12:00".
    final normalized = text.replaceAllMapped(RegExp(r'\s*([-,])\s*'), (m) => m[1]!);
    // "Mo-Fr 08:00-20:00, Sa 10:00-18:00": virgülden sonra gün gelirse yeni kural.
    final rules = normalized
        .split(';')
        .expand((r) => r.split(RegExp(r'(?<=\d),(?=[A-Za-z]{2}\b)')))
        .map((r) => r.trim())
        .where((r) => r.isNotEmpty);
    for (final rule in rules) {
      if (rule == '24/7') {
        for (final d in perDay) {
          d
            ..clear()
            ..add((0, _day));
        }
        continue;
      }
      final m = RegExp(r'^([A-Za-z]{2}(?:[-,][A-Za-z]{2})*)(?:\s+(.*))?$').firstMatch(rule);
      final List<int> days;
      final String times;
      if (m != null && !const {'of', 'cl'}.contains(rule.substring(0, 2).toLowerCase())) {
        final parsed = _days(m.group(1)!);
        if (parsed == null) return null;
        // Yalnız tatil günleri için kural: yok say.
        if (parsed.isEmpty) continue;
        days = parsed;
        times = (m.group(2) ?? '').trim();
      } else {
        days = const [0, 1, 2, 3, 4, 5, 6];
        times = rule;
      }
      if (times.isEmpty) return null;
      final spans = _times(times);
      if (spans == null) return null;
      for (final d in days) {
        perDay[d]
          ..clear()
          ..addAll(spans);
      }
    }
    final all = <(int, int)>[];
    for (var d = 0; d < 7; d++) {
      for (final (s, e) in perDay[d]) {
        // İki hafta boyunca aç: Pazar gecesinden Pazartesiye taşan saatler ve
        // hafta sonundan başa geçen aramalar için.
        for (final k in const [0, 1]) {
          all.add((k * _week + d * _day + s, k * _week + d * _day + e));
        }
      }
    }
    // Haftayı aşan kısım (Pazar 22:00-02:00) Pazartesinin başına da düşer.
    for (final (_, e) in [...all]) {
      if (e > 2 * _week) all.add((0, e - 2 * _week));
    }
    all.sort((a, b) => a.$1.compareTo(b.$1));
    final merged = <(int, int)>[];
    for (final span in all) {
      if (merged.isNotEmpty && span.$1 <= merged.last.$2) {
        final last = merged.removeLast();
        merged.add((last.$1, span.$2 > last.$2 ? span.$2 : last.$2));
      } else {
        merged.add(span);
      }
    }
    return OpeningHours._(merged);
  }

  /// "Mo-Fr,Su" → [0,1,2,3,4,6]. Tatiller atlanır; bilinmeyen ad → null.
  static List<int>? _days(String list) {
    final out = <int>{};
    for (final item in list.split(',')) {
      final parts = item.toLowerCase().split('-');
      if (parts.every((p) => p == 'ph' || p == 'sh')) continue;
      final a = _dayNames.indexOf(parts.first);
      final b = parts.length == 2 ? _dayNames.indexOf(parts.last) : a;
      if (a < 0 || b < 0 || parts.length > 2) return null;
      for (var d = a;; d = (d + 1) % 7) {
        out.add(d);
        if (d == b) break;
      }
    }
    return out.toList();
  }

  /// "08:00-12:00,13:00-02:00" → [(480, 720), (780, 1560)]; "off" → [].
  static List<(int, int)>? _times(String list) {
    final lower = list.toLowerCase();
    if (lower == 'off' || lower == 'closed') return const [];
    final out = <(int, int)>[];
    for (final item in list.split(',')) {
      final m = RegExp(r'^(\d{1,2}):(\d{2})-(\d{1,2}):(\d{2})$').firstMatch(item);
      if (m == null) return null;
      final s = int.parse(m[1]!) * 60 + int.parse(m[2]!);
      var e = int.parse(m[3]!) * 60 + int.parse(m[4]!);
      if (s >= _day || e > _day || int.parse(m[2]!) > 59 || int.parse(m[4]!) > 59) return null;
      if (e <= s) e += _day; // gece yarısını aşıyor (00:00-00:00 = 24 saat)
      out.add((s, e));
    }
    return out;
  }

  /// [at] anında açık mı, durum ne zaman değişiyor? Değişmiyorsa (7/24 açık
  /// ya da hiç açılmıyor) `change` null.
  ({bool open, DateTime? change}) stateAt(DateTime at) {
    final now = (at.weekday - 1) * _day + at.hour * 60 + at.minute;
    DateTime when(int minute) => DateTime(at.year, at.month, at.day, at.hour, at.minute)
        .add(Duration(minutes: minute - now));
    for (final (s, e) in _spans) {
      if (s <= now && now < e) {
        return (open: true, change: e - now >= _week ? null : when(e));
      }
      if (s > now) return (open: false, change: when(s));
    }
    return (open: false, change: null);
  }
}
