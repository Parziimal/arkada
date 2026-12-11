import 'dart:async';

import 'package:flutter/foundation.dart' show visibleForTesting;
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../core/geo/geo.dart';
import '../core/location/upload_policy.dart';
import '../core/routing/route_service.dart';
import '../data/models/meetup.dart';
import 'location_tracker.dart';
import 'providers.dart';
import 'settings_controller.dart';

/// Kuş uçuşu mesafeyi yola çevirmek için kaba çarpan.
const roadFactor = 1.3;

/// Rota olmadan (kuş uçuşu × [roadFactor], ortalama hız) tahmini ilerleme.
MeetupProgress straightLineProgress({
  required GeoPoint from,
  required GeoPoint to,
  required TravelMode mode,
  required DateTime at,
}) {
  final crow = haversineMeters(from, to);
  final road = crow * roadFactor;
  return MeetupProgress(
    distanceM: road,
    etaS: road / mode.averageSpeedMps,
    updatedAt: at,
    arrived: crow <= Meetup.arrivalRadiusM,
  );
}

/// Yol tarifi ekranı açık olan buluşmalar. O ekran rotaya göre daha doğru
/// mesafe/ETA yayınlıyor; arka plandaki kuş uçuşu tahmin onu ezmesin.
abstract final class ActiveMeetupNavigation {
  static final _open = <String, int>{};

  static void enter(String meetupId) =>
      _open[meetupId] = (_open[meetupId] ?? 0) + 1;

  static void leave(String meetupId) {
    final n = (_open[meetupId] ?? 0) - 1;
    if (n <= 0) {
      _open.remove(meetupId);
    } else {
      _open[meetupId] = n;
    }
  }

  static bool isOpen(String meetupId) => _open.containsKey(meetupId);

  @visibleForTesting
  static void reset() => _open.clear();
}

/// Kabul ettiğim buluşmalarda (D67):
/// - noktaya [Meetup.arrivalRadiusM] kadar yaklaşınca varış zamanımı BİR KEZ
///   kaydeder (hangi ekran açık olursa olsun; arka planda konum alınıyorsa
///   arka planda da),
/// - yarış modundaki buluşmalarda yoldayken mesafe/ETA'mı yayınlar (en sık
///   [raceInterval]'da bir, değişiklik anlamlıysa; bkz.
///   [MeetupProgress.worthPublishingAfter]). Böylece Google Haritalar gibi
///   başka bir uygulamayla giden arkadaş da sıralamada görünür.
///
/// Hayalet moddayken hiçbir şey yazmaz.
class MeetupReporter {
  MeetupReporter(this._ref);

  final Ref _ref;

  static const raceInterval = Duration(seconds: 15);

  /// Testlerde zamanı ilerletmek için.
  @visibleForTesting
  static DateTime Function() clock = DateTime.now;

  /// Bundan kötü doğruluktaki konumla "vardı" denmez (baz istasyonu konumu
  /// yüzlerce metre şaşabilir).
  static const maxArrivalAccuracyM = 50.0;

  List<Meetup> _meetups = const [];
  LocationSample? _last;
  bool _disposed = false;
  final _arrivalSent = <String>{};
  final _inFlight = <String>{};
  final _lastProgress = <String, MeetupProgress>{};
  final _driving = <String>{};

  void dispose() => _disposed = true;

  void onMeetups(List<Meetup> meetups) {
    _meetups = meetups;
    final s = _last;
    if (s != null) unawaited(_evaluate(s));
  }

  void onSample(LocationSample s) {
    _last = s;
    unawaited(_evaluate(s));
  }

  /// Bu buluşmaya arabayla mı gidiyorum? Bir kez taşıt hızı görülünce öyle
  /// kalır (kırmızı ışıkta durunca ETA yürüyüşe göre fırlamasın); harita
  /// modu "araba" ise baştan öyle sayılır.
  TravelMode modeFor(String meetupId, LocationSample s) {
    if (s.speedMps >= UploadPolicy.drivingSpeedMps) _driving.add(meetupId);
    final driving = _driving.contains(meetupId) ||
        _ref.read(settingsProvider).mapMode == MapMode.driving;
    return driving ? TravelMode.driving : TravelMode.walking;
  }

  Future<void> _evaluate(LocationSample s) async {
    if (_disposed) return;
    final uid = _ref.read(currentUidProvider);
    if (uid == null || _ref.read(settingsProvider).ghostMode) return;
    final repo = _ref.read(meetupRepoProvider);
    final now = clock();
    for (final m in _meetups) {
      if (!m.isLive(now) || m.statusOf(uid) != ParticipantStatus.accepted) {
        continue;
      }
      if (_inFlight.contains(m.id)) continue;
      final arrived =
          m.arrivals.containsKey(uid) || _arrivalSent.contains(m.id);
      final crow = haversineMeters(s.point, m.point);
      if (!arrived &&
          crow <= Meetup.arrivalRadiusM &&
          s.accuracyM <= maxArrivalAccuracyM) {
        _arrivalSent.add(m.id);
        _inFlight.add(m.id);
        try {
          await repo.markArrived(m.id, uid);
        } catch (_) {
          // Ağ/izin hatası: bir sonraki konumda tekrar denenir.
          _arrivalSent.remove(m.id);
        } finally {
          _inFlight.remove(m.id);
        }
        continue;
      }
      if (!m.race || arrived || ActiveMeetupNavigation.isOpen(m.id)) continue;
      final p = straightLineProgress(
        from: s.point,
        to: m.point,
        mode: modeFor(m.id, s),
        at: now,
      );
      final previous = _lastProgress[m.id] ?? m.progress[uid];
      if (previous != null &&
          now.difference(previous.updatedAt) < raceInterval) {
        continue;
      }
      if (!p.worthPublishingAfter(previous)) continue;
      _inFlight.add(m.id);
      try {
        await repo.publishProgress(m.id, uid, p);
        _lastProgress[m.id] = p;
      } catch (_) {
      } finally {
        _inFlight.remove(m.id);
      }
    }
  }
}

/// Uygulama genelinde tek; ana ekran izler (arka planda da yaşar).
final meetupReporterProvider = Provider<MeetupReporter>((ref) {
  final reporter = MeetupReporter(ref);
  ref.onDispose(reporter.dispose);
  ref.listen(
    acceptedMeetupsProvider,
    (_, meetups) => reporter.onMeetups(meetups),
    fireImmediately: true,
  );
  ref.listen(
    locationTrackerProvider.select((s) => s.me),
    (_, s) {
      if (s != null) reporter.onSample(s);
    },
    fireImmediately: true,
  );
  return reporter;
});
