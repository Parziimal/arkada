import 'dart:async';

import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

/// Uygulama kullanıcıya görünüyor mu? (D59)
///
/// Arka plana geçince hemen değil, [backgroundGrace] sonra `false` olur: fotoğraf
/// seçmek ya da bir bağlantıyı açıp dönmek gibi kısa çıkışlarda dinleyiciler
/// kapatılıp yeniden açılmasın. Ön plana dönünce hemen `true`.
///
/// Arkadaş konumu, durumu ve profili gibi dinleyiciler bunu izler: arka planda
/// kapanırlar (ağ ve işlemci uyanmaz, pil), son değerleri korunur. Benim
/// konumumu gönderen izleyici (LocationTracker) bundan etkilenmez.
class AppForeground extends Notifier<bool> with WidgetsBindingObserver {
  @visibleForTesting
  static Duration backgroundGrace = const Duration(seconds: 30);

  Timer? _toBackground;

  @override
  bool build() {
    final WidgetsBinding binding;
    try {
      binding = WidgetsBinding.instance;
    } catch (_) {
      return true; // Saf Dart testleri: bağlama yok, hep ön planda say.
    }
    binding.addObserver(this);
    ref.onDispose(() {
      binding.removeObserver(this);
      _toBackground?.cancel();
    });
    final s = binding.lifecycleState;
    return s == null || isVisible(s);
  }

  /// `inactive` (bildirim perdesi, izin penceresi) görünür sayılır.
  static bool isVisible(AppLifecycleState s) =>
      s == AppLifecycleState.resumed || s == AppLifecycleState.inactive;

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (isVisible(state)) {
      _toBackground?.cancel();
      _toBackground = null;
      if (!this.state) this.state = true;
      return;
    }
    _toBackground ??= Timer(backgroundGrace, () {
      _toBackground = null;
      this.state = false;
    });
  }
}

final appForegroundProvider = NotifierProvider<AppForeground, bool>(AppForeground.new);

/// Uygulama arka plandayken dinlemeyi bırakan akış: görünürken [open]'ın
/// akışı, arka planda hiç olay üretmeyen bir akış. Sağlayıcı yeniden
/// kurulurken önceki değer korunduğu için ekranlar son bilinen hali gösterir.
Stream<T> whileVisible<T>(Ref ref, Stream<T> Function() open) =>
    ref.watch(appForegroundProvider) ? open() : Stream<T>.fromFuture(Completer<T>().future);

/// Uygulama şu an görünüyor mu, toleranssız (D149): arka plana geçer geçmez
/// `false`. Bildirimler bunu izler: çıkıştan hemen sonra gelen mesaj da
/// bildirilsin. (Arka planda çizim olmadığı için ekranlar o arada mesajı
/// "görüldü" saymaz.)
class AppVisibleNow extends Notifier<bool> with WidgetsBindingObserver {
  @override
  bool build() {
    final WidgetsBinding binding;
    try {
      binding = WidgetsBinding.instance;
    } catch (_) {
      return true;
    }
    binding.addObserver(this);
    ref.onDispose(() => binding.removeObserver(this));
    final s = binding.lifecycleState;
    return s == null || AppForeground.isVisible(s);
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    final visible = AppForeground.isVisible(state);
    if (visible != this.state) this.state = visible;
  }
}

final appVisibleNowProvider = NotifierProvider<AppVisibleNow, bool>(AppVisibleNow.new);
