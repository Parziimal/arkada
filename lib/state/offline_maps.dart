import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../core/geo/geo.dart';
import '../core/map_style/offline_maps.dart';
import '../core/places/area_namer.dart';
import 'providers.dart';

final offlineMapsProvider = Provider<OfflineMaps>((ref) => const MapLibreOfflineMaps());

/// İndirilen bölgenin adı için semt/şehir (D154).
final areaNamerProvider = Provider<AreaNamer>((ref) => PhotonAreaNamer());

/// İndirilen bölgeler ve süren indirme (D151). Ekrandan çıkılsa da indirme
/// sürer; dönünce ilerleme görünür.
class OfflineMapsState {
  const OfflineMapsState({
    this.areas = const [],
    this.loaded = false,
    this.progress,
    this.failed = false,
  });

  final List<OfflineArea> areas;
  final bool loaded;

  /// İndirme sürüyorsa 0–1.
  final double? progress;

  /// Son indirme başarısız oldu mu.
  final bool failed;

  bool get downloading => progress != null;

  OfflineMapsState copyWith({
    List<OfflineArea>? areas,
    bool? loaded,
    double? Function()? progress,
    bool? failed,
  }) =>
      OfflineMapsState(
        areas: areas ?? this.areas,
        loaded: loaded ?? this.loaded,
        progress: progress != null ? progress() : this.progress,
        failed: failed ?? this.failed,
      );
}

class OfflineMapsController extends Notifier<OfflineMapsState> {
  /// Bulunduğum yerin çevresi: 10 km yarıçap (≈ 20 × 20 km, bir şehrin
  /// merkezi ve çevresi).
  static const radiusM = 10000.0;

  @override
  OfflineMapsState build() {
    Future.microtask(refresh);
    return const OfflineMapsState();
  }

  Future<void> refresh() async {
    try {
      final areas = await ref.read(offlineMapsProvider).list();
      if (ref.mounted) state = state.copyWith(areas: areas, loaded: true);
    } catch (_) {
      if (ref.mounted) state = state.copyWith(loaded: true);
    }
  }

  /// [center] çevresini indirir; başarılıysa `true`. Bölgenin adı semt ve
  /// şehirden ("Kadıköy, İstanbul"); bulunamazsa [fallbackName].
  Future<bool> download(GeoPoint center, String fallbackName) async {
    if (state.downloading) return false;
    state = state.copyWith(progress: () => 0, failed: false);
    var ok = true;
    try {
      final name = await ref.read(areaNamerProvider).nameOf(center) ?? fallbackName;
      if (!ref.mounted) return false;
      await ref.read(offlineMapsProvider).download(
            center: center,
            radiusM: radiusM,
            name: name,
            styleJson: ref.read(mapStyleProvider),
            onProgress: (p) {
              if (ref.mounted && state.downloading) state = state.copyWith(progress: () => p);
            },
          );
    } catch (_) {
      ok = false;
    }
    if (!ref.mounted) return ok;
    state = state.copyWith(progress: () => null, failed: !ok);
    await refresh();
    return ok;
  }

  Future<void> delete(int id) async {
    try {
      await ref.read(offlineMapsProvider).delete(id);
    } catch (_) {}
    await refresh();
  }
}

/// Haritanın son durduğu yer (kamera merkezi). Çevrimdışı harita ekranı
/// "haritada baktığım bölgeyi indir" için kullanır (D152).
class LastMapCenter extends Notifier<GeoPoint?> {
  @override
  GeoPoint? build() => null;

  void set(GeoPoint p) => state = p;
}

final lastMapCenterProvider = NotifierProvider<LastMapCenter, GeoPoint?>(LastMapCenter.new);

final offlineMapsControllerProvider =
    NotifierProvider<OfflineMapsController, OfflineMapsState>(OfflineMapsController.new);
