import 'dart:convert';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'providers.dart';

/// Yol tarifi alınan yerlerin sayacı (D148): hesap başına, yalnız bu
/// telefonda. Arama çubuğu örnek bir marka yerine en sık gidilen yeri yazar;
/// arama ekranında da tek dokunuşla aranır. Sunucuya gitmez.
class FrequentPlaces extends Notifier<Map<String, int>> {
  static String keyFor(String uid) => 'frequentPlaces.$uid';

  /// En çok bu kadar yer tutulur; dolunca en az kullanılan düşer.
  static const maxEntries = 30;

  @override
  Map<String, int> build() {
    final uid = ref.watch(currentUidProvider);
    if (uid == null) return const {};
    return decode(ref.read(sharedPrefsProvider).getString(keyFor(uid)));
  }

  static Map<String, int> decode(String? raw) {
    if (raw == null || raw.isEmpty) return const {};
    try {
      final m = jsonDecode(raw);
      if (m is! Map) return const {};
      return {
        for (final e in m.entries)
          if (e.key is String && e.value is int && (e.value as int) > 0)
            e.key as String: e.value as int,
      };
    } catch (_) {
      return const {};
    }
  }

  /// Bir yere yol tarifi açıldı. Aynı ad (büyük/küçük harf farkı olmadan)
  /// tek kayıt; son kullanılan sona taşınır (eşitlikte o kazanır).
  void record(String name) {
    final uid = ref.read(currentUidProvider);
    final n = name.trim();
    if (uid == null || n.isEmpty) return;
    final next = <String, int>{};
    var count = 0;
    for (final e in state.entries) {
      if (e.key.toLowerCase() == n.toLowerCase()) {
        count = e.value;
      } else {
        next[e.key] = e.value;
      }
    }
    next[n] = count + 1;
    while (next.length > maxEntries) {
      final least = next.entries.reduce((a, b) => b.value < a.value ? b : a);
      next.remove(least.key);
    }
    state = Map.unmodifiable(next);
    ref.read(sharedPrefsProvider).setString(keyFor(uid), jsonEncode(next));
  }

  /// Hesap silinince telefonda kalan sayaç da gitsin.
  static Future<void> forget(SharedPreferences prefs, String uid) => prefs.remove(keyFor(uid));
}

final frequentPlacesProvider =
    NotifierProvider<FrequentPlaces, Map<String, int>>(FrequentPlaces.new);

/// En sık yol tarifi alınan yer (eşitlikte en son kullanılan); yoksa null.
final topPlaceProvider = Provider<String?>((ref) {
  final m = ref.watch(frequentPlacesProvider);
  String? best;
  var bestCount = 0;
  for (final e in m.entries) {
    if (e.value >= bestCount) {
      best = e.key;
      bestCount = e.value;
    }
  }
  return best;
});
