import 'dart:async';

import 'package:flutter/widgets.dart'
    show AppLifecycleState, WidgetsBinding, visibleForTesting;
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../core/geo/geo.dart';
import '../core/geo/geo.dart' show GeoPoint;
import '../core/location/approx_sharing.dart';
import '../core/location/location_source.dart';
import '../core/location/sharing_engine.dart';
import '../core/location/upload_policy.dart';
import '../data/models/my_place.dart';
import '../data/models/user_location.dart';
import 'day_history.dart';
import 'places.dart';
import 'providers.dart';
import 'settings_controller.dart';

class TrackerState {
  const TrackerState({
    this.me,
    this.access,
    this.tracking = false,
    this.background = false,
    this.lastUploadAt,
  });

  final LocationSample? me;
  final LocationAccess? access;
  final bool tracking;
  final bool background;
  final DateTime? lastUploadAt;

  GeoPoint? get point => me?.point;

  bool get hasPermission =>
      access == LocationAccess.whileInUse || access == LocationAccess.always;

  TrackerState copyWith({
    LocationSample? me,
    LocationAccess? access,
    bool? tracking,
    bool? background,
    DateTime? lastUploadAt,
  }) =>
      TrackerState(
        me: me ?? this.me,
        access: access ?? this.access,
        tracking: tracking ?? this.tracking,
        background: background ?? this.background,
        lastUploadAt: lastUploadAt ?? this.lastUploadAt,
      );
}

/// Kendi konumumu izler, pil dostu politikayla Firestore'a yükler,
/// hayalet modda hiçbir şey göndermez.
class LocationTracker extends Notifier<TrackerState> {
  StreamSubscription<LocationSample>? _sub;
  Timer? _heartbeat;
  late SharingEngine _engine;
  late ApproxSharing _approx;
  String notificationTitle = 'Arkada';
  String notificationText = '';
  bool? _streamStationary;
  bool _streamFailed = false;
  PlaceKind? _place;

  LocationSource get _source => ref.read(locationSourceProvider);

  @override
  TrackerState build() {
    _engine = SharingEngine(publish: _publish, clear: _clear);
    _approx = ApproxSharing(publish: _publishApprox, clear: _clearApprox);
    _engine.setGhost(ref.read(settingsProvider).ghostMode);
    // Konumumu "yalnız semt" gören arkadaş var mı (D110)? Liste yüklenirken
    // (null) bir şey değişmez.
    ref.listen(
      friendsProvider.select((v) => v.value?.any((f) => f.seesApprox)),
      (_, any) {
        if (any == null) return;
        unawaited(_approx
            .setEnabled(any, last: _engine.ghost ? null : _engine.lastUploaded)
            .catchError((Object _) {}));
      },
      fireImmediately: true,
    );
    // Yerlerimden biri eklenip kaldırılınca etiket hemen düzelsin (D111);
    // yoksa hareketsizken 10 dk beklerdi.
    ref.listen(myPlacesProvider, (_, _) {
      final last = _engine.lastUploaded;
      if (last != null && !_engine.ghost) unawaited(_publish(last).catchError((Object _) {}));
    });
    // Pil paylaşımı açılıp kapanınca arkadaşlar hemen görsün (D116).
    ref.listen(settingsProvider.select((s) => s.shareBattery), (_, _) {
      final last = _engine.lastUploaded;
      if (last != null && !_engine.ghost) unawaited(_publish(last).catchError((Object _) {}));
    });
    ref.listen(settingsProvider.select((s) => s.ghostMode), (_, ghost) async {
      await _engine.setGhost(ghost);
      final uid = ref.read(currentUidProvider);
      if (uid != null) {
        unawaited(ref.read(userRepoProvider).setGhostMode(uid, ghost));
      }
      if (!state.tracking) return;
      // Süreli hayalet mod uygulama arka plandayken bitebilir (D134): akış
      // orada yeniden kurulamaz (D35). Var olan akışla gelen konumlar artık
      // gönderilir; ön plana dönünce kalp atışı akışı arka plan için kurar.
      if (appInForeground()) {
        _restart();
      } else {
        _streamFailed = true;
      }
    });
    ref.listen(settingsProvider.select((s) => s.backgroundSharing), (_, _) {
      if (state.tracking) _restart();
    });
    ref.onDispose(_stop);
    return const TrackerState();
  }

  /// Sunucu onayı bekleyen yazım varken gelen en yeni konum (§7.3 "toplu
  /// yükleme", D114).
  LocationSample? _pendingPublish;
  bool _publishing = false;

  /// Çevrimdışıyken Firestore her `set`'i kuyruğa alır ve bağlantı gelince
  /// HEPSİNİ tek tek gönderir: bir saatlik tünel ~240 yazım demekti. Burada bir
  /// yazım onaylanmadan yenisi gönderilmez; arada gelenlerden yalnız sonuncusu
  /// onay gelince gönderilir. Kuyrukta en çok bir yazım kalır.
  Future<void> _publish(LocationSample s) async {
    if (_publishing) {
      _pendingPublish = s;
      return;
    }
    _publishing = true;
    try {
      await _publishNow(s);
    } finally {
      _publishing = false;
      final next = _pendingPublish;
      _pendingPublish = null;
      if (next != null) unawaited(_publish(next).catchError((Object _) {}));
    }
  }

  @visibleForTesting
  bool get debugPublishPending => _pendingPublish != null;

  Future<void> _publishNow(LocationSample s) async {
    final uid = ref.read(currentUidProvider);
    if (uid == null) return;
    _place = placeAt(s.point, ref.read(myPlacesProvider), previous: _place);
    final battery = ref.read(settingsProvider).shareBattery
        ? await ref.read(batterySourceProvider).read()
        : null;
    await ref.read(locationRepoProvider).publish(UserLocation(
          uid: uid,
          point: s.point,
          updatedAt: s.time,
          accuracyM: s.accuracyM,
          heading: s.heading,
          speedMps: s.speedMps,
          place: _place,
          battery: battery,
          mocked: s.mocked,
        ));
    state = state.copyWith(lastUploadAt: DateTime.now());
    try {
      await _approx.onPublish(s);
    } catch (_) {
      // Bir sonraki yüklemede yeniden denenir.
    }
  }

  Future<void> _clear() async {
    // Hayalet mod: onay bekleyen konumdan sonra bir şey gönderilmesin.
    _pendingPublish = null;
    final uid = ref.read(currentUidProvider);
    if (uid == null) return;
    _approx.forget();
    try {
      await ref.read(locationRepoProvider).clear(uid);
    } catch (_) {}
    // Koşulsuz: hayalet modda eski bir semt belgesi de kalmasın.
    await _clearApprox();
  }

  Future<void> _publishApprox(GeoPoint cell, DateTime at) async {
    final uid = ref.read(currentUidProvider);
    if (uid == null) return;
    await ref.read(locationRepoProvider).publishApprox(uid, cell, at);
  }

  Future<void> _clearApprox() async {
    final uid = ref.read(currentUidProvider);
    if (uid == null) return;
    try {
      await ref.read(locationRepoProvider).clearApprox(uid);
    } catch (_) {}
  }

  Future<LocationAccess> refreshAccess() async {
    final a = await _source.checkAccess();
    state = state.copyWith(access: a);
    return a;
  }

  bool _navigating = false;

  /// Canlı navigasyon ekranı açık mı (D147). Açıkken konum her saniye alınır;
  /// akış yalnız uygulama ön plandayken yeniden kurulur (D35).
  void setNavigating(bool on) {
    // Ekran kapanırken uygulama da kapanıyor olabilir (sağlayıcı gitmiş).
    if (!ref.mounted || _navigating == on) return;
    _navigating = on;
    if (state.tracking && appInForeground()) _restart();
  }

  @visibleForTesting
  bool get debugNavigating => _navigating;

  /// İzin verildikten sonra çağrılır.
  Future<void> start() async {
    final access = await refreshAccess();
    if (!state.hasPermission) {
      state = state.copyWith(access: access, tracking: false);
      return;
    }
    final first = await _source.current();
    if (first != null) await _onSample(first);
    _restart();
  }

  bool get _wantsBackground {
    final s = ref.read(settingsProvider);
    // Hayalet modda arka plana gerek yok: hiçbir şey gönderilmiyor.
    return !s.ghostMode && s.backgroundSharing;
  }

  void _restart() {
    _sub?.cancel();
    final background = _wantsBackground;
    final stationary = _engine.isStationary;
    _streamStationary = stationary;
    _streamFailed = false;
    _sub = _source
        .samples(
          background: background,
          // Canlı navigasyonda filtre yok, saniyede bir örnek (D147). Yükleme
          // sıklığını yine yükleme politikası belirler.
          distanceFilterM: _navigating
              ? 0
              : _engine.policy.distanceFilterFor(stationary: stationary),
          notificationTitle: notificationTitle,
          notificationText: notificationText,
        )
        .listen(_onSample, onError: (Object e) {
          // Örn. Android'in ön plan servisini reddetmesi: akış ölü. Uygulama
          // ön plana gelince bir sonraki kalp atışında yeniden kurulur.
          _streamFailed = true;
        });
    _heartbeat?.cancel();
    _heartbeat = Timer.periodic(const Duration(minutes: 1), (_) async {
      await _engine.heartbeat();
      // Akışı yeniden kurmak (hareketsizlik değişince mesafe filtresi için
      // ya da akış hata verdiyse) YALNIZ uygulama ön plandayken: bkz.
      // [appInForeground]. Arka plandayken mevcut akış olduğu gibi sürer.
      final wantsNewFilter = _engine.isStationary != _streamStationary;
      if ((wantsNewFilter || _streamFailed) && appInForeground()) _restart();
    });
    state = state.copyWith(tracking: true, background: background);
  }

  Future<void> _onSample(LocationSample s) async {
    state = state.copyWith(me: s);
    unawaited(ref.read(backendProvider).demoWorld?.recenterIfFar(s.point));
    // "Bugün" (D115): yalnız telefonda; hayalet modda kayıt durur.
    if (!_engine.ghost) {
      try {
        ref.read(dayHistoryProvider.notifier).record(s);
      } catch (_) {}
    }
    try {
      await _engine.onSample(s);
    } catch (_) {
      // Ağ hatası: bir sonraki örnekte tekrar denenir.
    }
  }

  /// Testler ve demo için: konumu elle ayarla.
  Future<void> injectSample(LocationSample s) => _onSample(s);

  /// Test için: bir sonraki kalp atışında akış yeniden kurulmak istensin
  /// (hareketsizlik durumu değişmiş gibi). Uygulama arka plandaysa bu istek
  /// ön plana dönülene kadar bekletilir (D35).
  @visibleForTesting
  void debugRequestRestart() => _streamStationary = null;

  void _stop() {
    _sub?.cancel();
    _heartbeat?.cancel();
  }

  Future<void> stop() async {
    _stop();
    state = state.copyWith(tracking: false);
  }
}

final locationTrackerProvider =
    NotifierProvider<LocationTracker, TrackerState>(LocationTracker.new);

/// Uygulama şu an ön planda mı? (Durum henüz bilinmiyorsa evet.)
///
/// Konum akışı arka plandayken yeniden kurulmamalı: Android 12+ arka plandaki
/// uygulamanın konum ön plan servisini yeniden başlatmasını reddediyor
/// (`ForegroundServiceStartNotAllowedException`) ve eski akış kapandığı için
/// arka planda paylaşım tamamen duruyordu (CI run 18, DECISIONS D35). iOS'ta da
/// "kullanırken" izniyle konum güncellemeleri arka planda yeniden başlatılamaz.
bool appInForeground() {
  final s = WidgetsBinding.instance.lifecycleState;
  return s == null || s == AppLifecycleState.resumed;
}
