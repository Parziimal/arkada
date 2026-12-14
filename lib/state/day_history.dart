import 'package:flutter/foundation.dart' show visibleForTesting;
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../core/location/day_history.dart';
import '../core/location/upload_policy.dart' show LocationSample;
import 'app_lifecycle.dart';
import 'providers.dart';

class DayHistoryState {
  const DayHistoryState({this.enabled = false, this.days = const {}});

  /// Kişi "Bugün"ü açtı mı (isteğe bağlı, varsayılan kapalı).
  final bool enabled;

  /// Gün ("2026-12-14") → o günün noktaları, eskiden yeniye.
  final Map<String, List<TrackPoint>> days;

  /// Kaydı olan günler, en yenisi önce.
  List<String> get dayKeys => days.keys.toList()..sort((a, b) => b.compareTo(a));
}

/// "Bugün" (§5.10, D115): rotayı hesap başına, YALNIZ bu telefonda tutar.
///
/// Her gün ayrı bir anahtarda (`history.<uid>.d.2026-12-14`): yazarken yalnız
/// bugünün metni değişir. Yazım en çok dakikada bir; arada biriken son nokta
/// uygulama arka plana geçince ya da sağlayıcı kapanınca yazılır.
class DayHistoryNotifier extends Notifier<DayHistoryState> {
  static String onKey(String uid) => 'history.$uid.on';
  static String dayPrefix(String uid) => 'history.$uid.d.';

  static const saveEvery = Duration(minutes: 1);

  @visibleForTesting
  static DateTime Function() clock = DateTime.now;

  String? _uid;
  late SharedPreferences _prefs;
  (String key, String value, DateTime at)? _pending;
  DateTime? _savedAt;

  @override
  DayHistoryState build() {
    final uid = ref.watch(currentUidProvider);
    _prefs = ref.read(sharedPrefsProvider);
    _uid = uid;
    _pending = null;
    _savedAt = null;
    if (uid == null) return const DayHistoryState();
    // Çıkış ya da hesap değişimi: önceki hesabın bekleyen noktası kaybolmasın.
    ref.onDispose(flush);
    ref.listen(appForegroundProvider, (_, visible) {
      if (!visible) flush();
    });
    final now = clock();
    final days = <String, List<TrackPoint>>{};
    final prefix = dayPrefix(uid);
    for (final key in _prefs.getKeys().where((k) => k.startsWith(prefix)).toList()) {
      final day = key.substring(prefix.length);
      if (DayHistory.expired(day, now)) {
        _prefs.remove(key);
        continue;
      }
      final points = DayHistory.decode(_prefs.getString(key));
      if (points.isNotEmpty) days[day] = List.unmodifiable(points);
    }
    return DayHistoryState(enabled: _prefs.getBool(onKey(uid)) ?? false, days: Map.unmodifiable(days));
  }

  /// Konum izleyicisinden gelen her örnek (hayalet modda çağrılmaz).
  void record(LocationSample s) {
    final uid = _uid;
    if (uid == null || !state.enabled) return;
    final day = DayHistory.dayKey(s.time);
    final today = state.days[day] ?? const <TrackPoint>[];
    if (!DayHistory.shouldRecord(today.isEmpty ? null : today.last, s)) return;
    var next = [...today, TrackPoint(s.time, s.point)];
    if (next.length > DayHistory.maxPerDay) {
      next = next.sublist(next.length - DayHistory.maxPerDay);
    }
    final days = {...state.days, day: List<TrackPoint>.unmodifiable(next)};
    if (!state.days.containsKey(day)) {
      // Yeni gün: süresi dolanlar gitsin.
      final now = clock();
      for (final old in days.keys.where((k) => DayHistory.expired(k, now)).toList()) {
        days.remove(old);
        _prefs.remove(dayPrefix(uid) + old);
      }
    }
    state = DayHistoryState(enabled: true, days: Map.unmodifiable(days));
    _pending = (dayPrefix(uid) + day, DayHistory.encode(next), s.time);
    final saved = _savedAt;
    if (saved == null || s.time.difference(saved).abs() >= saveEvery) flush();
  }

  /// Bekleyen noktayı telefona yaz.
  void flush() {
    final p = _pending;
    if (p == null) return;
    _pending = null;
    _savedAt = p.$3;
    _prefs.setString(p.$1, p.$2);
  }

  @visibleForTesting
  bool get debugHasPending => _pending != null;

  void setEnabled(bool on) {
    final uid = _uid;
    if (uid == null) return;
    if (on) {
      _prefs.setBool(onKey(uid), true);
      state = DayHistoryState(enabled: true, days: state.days);
    } else {
      // Kapatmak tutulanları da siler: "kapattım ama duruyor" olmasın.
      _prefs.remove(onKey(uid));
      clear();
      state = const DayHistoryState();
    }
  }

  /// Bütün günleri sil (kayıt açık kalır).
  void clear() {
    final uid = _uid;
    if (uid == null) return;
    _pending = null;
    _savedAt = null;
    _removeDays(_prefs, uid);
    state = DayHistoryState(enabled: state.enabled);
  }

  static void _removeDays(SharedPreferences prefs, String uid) {
    final prefix = dayPrefix(uid);
    for (final key in prefs.getKeys().where((k) => k.startsWith(prefix)).toList()) {
      prefs.remove(key);
    }
  }

  /// Hesap silinince telefonda kalan geçmiş de gitsin.
  static Future<void> forget(SharedPreferences prefs, String uid) async {
    _removeDays(prefs, uid);
    await prefs.remove(onKey(uid));
  }
}

final dayHistoryProvider =
    NotifierProvider<DayHistoryNotifier, DayHistoryState>(DayHistoryNotifier.new);
