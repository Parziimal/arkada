import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../core/geo/geo.dart';
import '../core/map_style/map_theme.dart';
import '../core/map_style/sun_times.dart';
import 'location_tracker.dart';
import 'providers.dart';
import 'settings_controller.dart';

/// Şimdiki zaman (testlerde sabitlenir).
final clockProvider = Provider<DateTime Function()>((ref) => DateTime.now);

/// Güneş hesabı için yaklaşık konum: ≈ 10 km'ye yuvarlanır ki konum her
/// değiştiğinde tema yeniden hesaplanmasın. Konum yoksa tohum merkezi ya da
/// İstanbul.
final sunPlaceProvider = Provider<GeoPoint>((ref) {
  final p = ref.watch(locationTrackerProvider.select((s) {
    final q = s.point;
    return q == null ? null : GeoPoint((q.lat * 10).round() / 10, (q.lng * 10).round() / 10);
  }));
  return p ?? ref.read(backendProvider).seed?.center ?? const GeoPoint(41.0082, 28.9784);
});

/// Kış ayları mı: kuzey yarıkürede Aralık–Şubat, güneyde Haziran–Ağustos
/// (D129).
bool isWinterMonth(DateTime local, double lat) {
  final m = local.month;
  return lat >= 0 ? (m == 12 || m <= 2) : (m >= 6 && m <= 8);
}

/// Haritada şu an kullanılacak tema (D87): seçili tema; "mevsimsel tema"
/// açıksa kış aylarında gündüz Kış (D129); "otomatik gece" açıksa güneş
/// battıktan 30 dk sonra Gece, doğduktan 30 dk sonra yine gündüz teması.
/// Geçiş anı için zamanlayıcı kurulur; uygulama arka plandayken kaçırılırsa
/// öne gelince ilk karede düzelir.
final effectiveMapThemeProvider =
    NotifierProvider<EffectiveMapTheme, MapThemeId>(EffectiveMapTheme.new);

class EffectiveMapTheme extends Notifier<MapThemeId> {
  Timer? _timer;

  @override
  MapThemeId build() {
    _timer?.cancel();
    ref.onDispose(() => _timer?.cancel());
    final chosen = ref.watch(settingsProvider.select((s) => s.mapTheme));
    final auto = ref.watch(settingsProvider.select((s) => s.autoNightMap));
    final seasonal = ref.watch(settingsProvider.select((s) => s.seasonalMap));
    // Koyu temalar (Gece, Neon) zaten gece için; Yüksek kontrast bilinçli bir
    // erişilebilirlik seçimi: ikisi de değişmez (D113, D129).
    final fixed = MapPalette.of(chosen).dark || chosen == MapThemeId.contrast;
    if (fixed || (!auto && !seasonal)) return chosen;
    final at = ref.watch(sunPlaceProvider);
    final now = ref.read(clockProvider)();
    final day = seasonal && isWinterMonth(now, at.lat) ? MapThemeId.winter : chosen;
    // Ay değişimini de kaçırmamak için en geç 6 saatte bir yeniden bakılır.
    var wait = const Duration(hours: 6);
    var night = false;
    if (auto) {
      final s = nightState(now, at.lat, at.lng);
      night = s.night;
      wait = s.next.difference(now.toUtc()) + const Duration(seconds: 5);
      if (wait < const Duration(minutes: 1)) wait = const Duration(minutes: 1);
      if (wait > const Duration(hours: 6)) wait = const Duration(hours: 6);
    }
    _timer = Timer(wait, ref.invalidateSelf);
    return night ? MapThemeId.night : day;
  }

  /// Uygulama öne gelince: arka planda geçen süre zamanlayıcıyı geciktirmiş
  /// olabilir.
  void recheck() => ref.invalidateSelf();
}
