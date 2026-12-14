import '../geo/approx_grid.dart';
import '../geo/geo.dart';
import 'upload_policy.dart';

/// Yaklaşık konum belgesini (`approxLocations/{uid}`, D110) ne zaman
/// yazacağına karar veren saf mantık.
///
/// - Yalnız konumunu "yalnız semt" olarak gören en az bir arkadaş varsa
///   çalışır; yoksa belge hiç yazılmaz (Spark kotası, veri azaltma).
/// - Tam konum her yüklendiğinde çağrılır; hücre değiştiyse ya da son
///   yazımın üstünden [refresh] geçtiyse yazar. Böylece hareketsizken de
///   "x dk önce" tam konumunkiyle aynı hızda tazelenir, ama hücre içindeki
///   her adım sunucuya gitmez.
class ApproxSharing {
  ApproxSharing({required this.publish, required this.clear});

  final Future<void> Function(GeoPoint cell, DateTime at) publish;
  final Future<void> Function() clear;

  /// Tam konum hareketsizken 10 dakikada bir yüklenir; zamanlayıcı kayması
  /// bir tazelemeyi atlatmasın diye biraz kısa.
  static const refresh = Duration(minutes: 9);

  bool _enabled = false;
  GeoPoint? _cell;
  DateTime? _lastAt;

  bool get enabled => _enabled;
  GeoPoint? get cell => _cell;

  /// Tam konum yüklendi (ya da hayalet moddan çıkınca yeniden paylaşıldı).
  Future<void> onPublish(LocationSample s) async {
    if (!_enabled) return;
    final next = ApproxGrid.next(s.point, _cell);
    final last = _lastAt;
    if (next == _cell && last != null && s.time.difference(last) < refresh) return;
    await publish(next, s.time);
    _cell = next;
    _lastAt = s.time;
  }

  /// "Yalnız semt" gören arkadaş var mı. Açılınca son konum (hayalet modda
  /// değilse) hemen yazılır; kapanınca belge silinir.
  Future<void> setEnabled(bool on, {LocationSample? last}) async {
    if (on == _enabled) return;
    _enabled = on;
    if (on) {
      if (last != null) await onPublish(last);
    } else {
      forget();
      await clear();
    }
  }

  /// Hayalet mod / çıkış: bir sonraki yazım hücreyi baştan hesaplasın.
  void forget() {
    _cell = null;
    _lastAt = null;
  }
}
