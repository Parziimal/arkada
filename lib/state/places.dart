import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../core/geo/geo.dart';
import '../data/models/my_place.dart';
import 'providers.dart';

/// Ev, iş, okul (D111): hesap başına, yalnız bu telefonda.
class MyPlaces extends Notifier<Map<PlaceKind, GeoPoint>> {
  static String keyFor(String uid) => 'places.$uid';

  String? get _key {
    final uid = ref.read(currentUidProvider);
    return uid == null ? null : keyFor(uid);
  }

  @override
  Map<PlaceKind, GeoPoint> build() {
    final uid = ref.watch(currentUidProvider);
    if (uid == null) return const {};
    return decodePlaces(ref.read(sharedPrefsProvider).getString(keyFor(uid)));
  }

  void set(PlaceKind kind, GeoPoint point) => _save({...state, kind: point});

  void remove(PlaceKind kind) => _save({...state}..remove(kind));

  void _save(Map<PlaceKind, GeoPoint> places) {
    final key = _key;
    if (key == null) return;
    state = Map.unmodifiable(places);
    final prefs = ref.read(sharedPrefsProvider);
    if (places.isEmpty) {
      prefs.remove(key);
    } else {
      prefs.setString(key, encodePlaces(places));
    }
  }

  /// Hesap silinince telefonda kalan yerler de gitsin.
  static Future<void> forget(SharedPreferences prefs, String uid) => prefs.remove(keyFor(uid));
}

final myPlacesProvider =
    NotifierProvider<MyPlaces, Map<PlaceKind, GeoPoint>>(MyPlaces.new);
