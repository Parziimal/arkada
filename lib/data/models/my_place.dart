import 'dart:convert';

import '../../core/geo/geo.dart';

/// Kişinin kendi yerleri (GELISTIRME_PLANI §5.5, DECISIONS D111). Koordinatlar
/// yalnız telefonda kalır; sunucuya ve arkadaşlara yalnız "evde" gibi bir
/// etiket gider ([UserLocation.place]).
enum PlaceKind {
  home('🏠'),
  work('💼'),
  school('🎓');

  const PlaceKind(this.emoji);

  final String emoji;

  static PlaceKind? parse(Object? v) {
    for (final k in values) {
      if (k.name == v) return k;
    }
    return null;
  }
}

/// Bir yere girmek için ona bu kadar yaklaşmak gerekir...
const double placeEnterM = 150;

/// ...ve çıkmış sayılmak için bu kadar uzaklaşmak. Aradaki pay, kapının
/// önünde oynayan GPS "evde / değil" diye titremesin diye.
const double placeExitM = 250;

/// [p] şu an hangi yerimde? Bir önceki yerde ([previous]) çıkış payı içinde
/// kalındıkça o korunur; değilse giriş yarıçapındaki en yakın yer.
PlaceKind? placeAt(GeoPoint p, Map<PlaceKind, GeoPoint> places, {PlaceKind? previous}) {
  final prev = previous == null ? null : places[previous];
  if (prev != null && haversineMeters(p, prev) <= placeExitM) return previous;
  PlaceKind? best;
  var bestD = placeEnterM;
  for (final MapEntry(:key, :value) in places.entries) {
    final d = haversineMeters(p, value);
    if (d <= bestD) {
      best = key;
      bestD = d;
    }
  }
  return best;
}

String encodePlaces(Map<PlaceKind, GeoPoint> places) => jsonEncode({
      for (final MapEntry(:key, :value) in places.entries) key.name: [value.lat, value.lng],
    });

Map<PlaceKind, GeoPoint> decodePlaces(String? json) {
  if (json == null) return const {};
  try {
    final m = jsonDecode(json) as Map<String, dynamic>;
    return {
      for (final MapEntry(:key, :value) in m.entries)
        if (PlaceKind.parse(key) case final k?)
          if (value case [final num lat, final num lng]) k: GeoPoint(lat.toDouble(), lng.toDouble()),
    };
  } catch (_) {
    return const {};
  }
}
