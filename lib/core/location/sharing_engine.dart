import 'upload_policy.dart';

/// Konum örneklerini alıp ne zaman yükleneceğine karar veren saf mantık.
///
/// Hayalet mod açıkken hiçbir şey yüklenmez ve açıldığı anda sunucudaki konum silinir.
class SharingEngine {
  SharingEngine({
    required this.publish,
    required this.clear,
    this.policy = const UploadPolicy(),
    DateTime Function()? clock,
  }) : _clock = clock ?? DateTime.now;

  final Future<void> Function(LocationSample sample) publish;
  final Future<void> Function() clear;
  final UploadPolicy policy;
  final DateTime Function() _clock;

  bool _ghost = false;
  LocationSample? _lastUploaded;
  LocationSample? _lastSample;
  LocationSample? _anchor;
  DateTime? _stationarySince;

  bool get ghost => _ghost;
  LocationSample? get lastSample => _lastSample;
  LocationSample? get lastUploaded => _lastUploaded;

  bool get isStationary =>
      _stationarySince != null &&
      _clock().difference(_stationarySince!) >= policy.stationaryAfter;

  /// Yeni konum örneği. Yüklendiyse true döner.
  Future<bool> onSample(LocationSample s) async {
    _lastSample = s;
    _stationarySince = policy.updateStationarySince(
      sample: s,
      anchor: _anchor,
      stationarySince: _stationarySince,
    );
    if (_stationarySince == null) {
      _anchor = s;
    } else {
      _anchor ??= s;
    }
    if (_ghost) return false;
    if (policy.shouldUpload(
      sample: s,
      lastUploaded: _lastUploaded,
      stationarySince: _stationarySince,
    )) {
      await publish(s);
      _lastUploaded = s;
      return true;
    }
    return false;
  }

  /// Hareketsizken cihaz yeni örnek üretmeyebilir (distanceFilter). Periyodik
  /// "hâlâ buradayım" yüklemesi için zamanlayıcıdan çağrılır.
  Future<bool> heartbeat() async {
    final last = _lastSample;
    if (_ghost || last == null) return false;
    final now = _clock();
    final refreshed = LocationSample(
      point: last.point,
      time: now,
      speedMps: 0,
      accuracyM: last.accuracyM,
      heading: last.heading,
    );
    final due = _lastUploaded == null ||
        now.difference(_lastUploaded!.time) >= policy.stationaryInterval;
    if (!due) return false;
    await publish(refreshed);
    _lastUploaded = refreshed;
    return true;
  }

  Future<void> setGhost(bool ghost) async {
    if (_ghost == ghost) return;
    _ghost = ghost;
    if (ghost) {
      _lastUploaded = null;
      await clear();
    } else if (_lastSample != null) {
      // Hayalet moddan çıkınca hemen konumu paylaş.
      final s = _lastSample!;
      await publish(s);
      _lastUploaded = s;
    }
  }
}
