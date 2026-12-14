import 'dart:math' as math;
import 'dart:convert';

import 'package:flutter/animation.dart' show Curves;
import 'package:flutter/foundation.dart';
import 'package:flutter/scheduler.dart' show SchedulerBinding;
import 'package:flutter/services.dart';
import 'package:maplibre_gl/maplibre_gl.dart';

import '../../core/geo/approx_grid.dart';
import '../../core/geo/avatar_clusters.dart';
import '../../core/geo/geo.dart';
import '../../core/map_style/map_style.dart';
import '../../data/models/app_user.dart';
import '../../theme/motion.dart';
import '../../widgets/avatar_renderer.dart';

/// Haritada gösterilecek bir kişi.
class PersonMarker {
  const PersonMarker({
    required this.user,
    required this.point,
    this.isMe = false,
    this.stale = false,
    this.statusEmoji,
    this.ring = AvatarRenderer.defaultHighlight,
    this.baseRing,
    this.approx = false,
    this.heading,
    this.moving = false,
  });

  final AppUser user;
  final GeoPoint point;
  final bool isMe;
  final bool stale;

  /// Yalnız semt (D110): [point] hücre merkezi; altına ~800 m'lik yarı
  /// saydam bir daire çizilir.
  final bool approx;

  /// Avatarın sağ üstündeki küçük durum rozeti (D53), yoksa null.
  final String? statusEmoji;

  /// Kendi avatarımın ([isMe]) halka rengi: seçili vurgu rengi (D106).
  final Color ring;

  /// Arkadaş halkasının rengi (harita teması, Neon'da camgöbeği, D138);
  /// null: beyaz.
  final Color? baseRing;

  /// Gidilen yön (derece, kuzeyden saat yönünde); null: ok yok (D126).
  /// Yalnız kendi avatarımda, hareket ederken.
  final double? heading;

  /// Yürüyor ya da araçta (konum taze; D96). Konumu her güncellenişinde
  /// avatarın dibinde bir nabız dalgası (D132).
  final bool moving;

  String get imageId => 'avatar-${user.uid}-${stale ? 's' : 'f'}${isMe ? '-me' : ''}';

  /// Görsel değişti mi anlamak için imza.
  String get imageSignature => [
        user.displayName,
        user.emoji,
        user.colorValue,
        user.photoBase64?.hashCode,
        stale,
        isMe,
        statusEmoji,
        if (isMe)
          ring.toARGB32()
        else if (baseRing != null)
          baseRing!.toARGB32(),
      ].join('|');
}

class MeetupMarker {
  const MeetupMarker({required this.id, required this.title, required this.point});

  final String id;
  final String title;
  final GeoPoint point;
}

LatLng toLatLng(GeoPoint p) => LatLng(p.lat, p.lng);
GeoPoint toGeo(LatLng p) => GeoPoint(p.latitude, p.longitude);

/// Kamera hareketi. Ekran kapanırken yerel harita gitmiş olabilir
/// (eklenti MAP_NOT_READY fırlatır); o zaman hareket sessizce atlanır.
Future<void> safeCamera(
  MapLibreMapController? c,
  Future<void> Function(MapLibreMapController c) move,
) async {
  if (c == null) return;
  try {
    await move(c);
  } on PlatformException catch (e) {
    debugPrint('harita kamerası: ${e.code} ${e.message}');
  }
}

/// Kamerayı [update]'e götürür: [animate] doğruysa kayarak, değilse doğrudan.
/// Sistemde "animasyonları kaldır" açıkken ekranlar `animate: false` verir
/// (D108).
Future<void> moveCameraTo(
  MapLibreMapController? c,
  CameraUpdate update, {
  required bool animate,
  Duration? duration,
}) =>
    safeCamera(
      c,
      (c) async => animate
          ? await c.animateCamera(update, duration: duration)
          : await c.moveCamera(update),
    );

/// Avatar / buluşma / rota katmanlarını yönetir. GeoJSON kaynakları sadece
/// veri değiştiğinde güncellenir.
class MapLayers {
  MapLayers(this.controller);

  final MapLibreMapController controller;

  static const peopleSource = 'people';
  static const peopleLayer = 'people-layer';
  static const approxLayer = 'people-approx-layer';
  static const headingLayer = 'me-heading-layer';
  static const pulseLayer = 'people-pulse-layer';
  static const meetupSource = 'meetups';
  static const meetupLayer = 'meetups-layer';
  static const routeSource = 'route';
  static const routeLayer = 'route-layer';
  static const routeCasingLayer = 'route-casing';
  static const meetupPinImage = 'meetup-pin';

  /// Yer iğnesinin görsel adı (D125): simgenin kod noktalarıyla.
  static String placePinImage(String emoji) =>
      'place-pin-${emoji.runes.map((r) => r.toRadixString(16)).join('-')}';
  static const placeSource = 'place';
  static const placeLayer = 'place-layer';
  static const placesSource = 'places';
  static const placesLayer = 'places-layer';
  static const altRouteSource = 'route-alternatives';
  static const altRouteLayer = 'route-alternatives-layer';

  bool _ready = false;
  bool _disposed = false;

  /// Haritaya eklenmiş yer iğnesi simgeleri (D125).
  final _placePins = <String>{};
  Future<void> _tail = Future<void>.value();
  final _imageSignatures = <String, String>{};

  /// Haritaya eklenen avatar görsellerinin imzaları (rozet dahil), testler için.
  @visibleForTesting
  Map<String, String> get debugImageSignatures => Map.unmodifiable(_imageSignatures);
  String? _lastPeople;
  String? _lastMeetups;
  String? _lastRoute;
  String? _lastPlace;
  String? _lastAlt;

  /// Konumu değişen avatar eski yerinden yenisine kayarak gitsin mi (§4.6,
  /// D107). Ekran, sistemdeki "animasyonları kaldır" ayarına göre verir.
  bool animateMoves = false;

  /// Kayma süresi ve en sık gönderim aralığı (~25 kare/sn yeter; her karede
  /// GeoJSON göndermek pil yer).
  static const moveDuration = Duration(milliseconds: 600);
  static const _frameGap = Duration(milliseconds: 40);

  /// Bu uzaklığın üstündeki sıçrama kaydırılmaz (uygulamaya dönüş, ışınlanma):
  /// kilometrelerce kayan avatar yanlış yol izlenimi verir.
  static const _maxSlideMeters = 2000.0;

  List<PersonMarker> _people = const [];

  /// Kişilerin gerçek (kayma bitince varılacak) konumları.
  var _targets = <String, GeoPoint>{};

  /// Kameranın son zoom'u; bilinmeden kümeleme yapılmaz (D123).
  double? _zoom;

  /// Kümeler: önder uid → üyeler (önder başta); [_hidden] önder dışındakiler.
  var _clusters = const <String, List<String>>{};
  var _hidden = const <String>{};

  /// Şu anki kümeler, testler için.
  @visibleForTesting
  Map<String, List<String>> get debugClusters => Map.unmodifiable(_clusters);

  var _shown = <String, GeoPoint>{};
  var _from = <String, GeoPoint>{};
  var _to = <String, GeoPoint>{};
  bool _sliding = false;
  Duration? _animStart;
  Duration? _lastFrameSent;
  int? _frameCallback;
  bool _frameInFlight = false;

  /// Her setPeople bir artırır: eski kaymanın sırada bekleyen karesi, yeni
  /// konumların üstüne yazılmasın.
  int _peopleGen = 0;

  /// Ekranda şu an çizilen avatar konumları (kayma sürerken ara konum).
  @visibleForTesting
  Map<String, GeoPoint> get debugShownPeople => Map.unmodifiable(_shown);

  /// Kayma ya da zıplama sürüyor mu.
  @visibleForTesting
  bool get debugAnimating => _frameCallback != null || _frameInFlight;

  /// Dokunulan avatarın zıplaması (§4.7, D128): kimin, ne zaman başladı ve
  /// o anki boyut çarpanı.
  static const bounceDuration = Duration(milliseconds: 450);
  String? _bounceUid;
  Duration? _bounceStart;
  double _bounceScale = 1;

  /// Hareket eden arkadaşın konumu güncellenince dibinde genişleyip sönen
  /// halka (§4.6, D132): uid → başlangıç (ilk karede konur). Sürekli değil,
  /// yalnız güncellemede: harita boşta kare çizmez (pil).
  static const pulseDuration = Duration(milliseconds: 1200);
  final _pulseStart = <String, Duration?>{};
  final _pulse = <String, double>{};

  /// Süren dalgalar ve ilerlemeleri (0–1), testler için.
  @visibleForTesting
  Map<String, double> get debugPulses => Map.unmodifiable(_pulse);

  /// Zıplayan avatarın o anki boyut çarpanı, testler için.
  @visibleForTesting
  ({String uid, double scale})? get debugBounce =>
      _bounceUid == null ? null : (uid: _bounceUid!, scale: _bounceScale);

  bool get ready => _ready && !_disposed;

  /// Harita ekranı kapanırken çağrılır: sırada bekleyen ve yarım kalan
  /// güncellemeler sessizce durur.
  void dispose() {
    _disposed = true;
    _ready = false;
    _stopAnimations();
  }

  /// Kaymayı durdurur; avatar zıplıyorsa ya da dalga sürüyorsa kareler
  /// onlar için sürer.
  void _stopSlide() {
    _sliding = false;
    _animStart = null;
    if (_bounceUid == null && _pulseStart.isEmpty) _stopAnimations();
  }

  void _stopAnimations() {
    final id = _frameCallback;
    if (id != null) SchedulerBinding.instance.cancelFrameCallbackWithId(id);
    _frameCallback = null;
    _sliding = false;
    _animStart = null;
    _lastFrameSent = null;
    _bounceUid = null;
    _bounceStart = null;
    _bounceScale = 1;
    _pulseStart.clear();
    _pulse.clear();
  }

  /// Harita işlemlerini sırayla çalıştırır (aynı anda gelen iki güncelleme
  /// birbirinin arasına girmez) ve yerel haritanın hatalarını yakalar.
  /// Ekran kapanırken ya da Android aktiviteyi yeniden kurarken yerel harita
  /// gitmiş olabilir; o zaman eklenti MAP_NOT_READY fırlatır. Bu bir çökme
  /// sebebi değildir: işlem atlanır, ekran açıksa bir sonraki eşitleme
  /// her şeyi baştan gönderir.
  Future<void> _run(String what, Future<void> Function() op) {
    final next = _tail.then((_) async {
      if (_disposed) return;
      try {
        await op();
      } on PlatformException catch (e) {
        if (_disposed) return;
        debugPrint('MapLayers.$what: ${e.code} ${e.message}');
        _imageSignatures.clear();
        _placePins.clear();
        _lastPeople = _lastMeetups = _lastRoute = _lastPlace = _lastPlaces = _lastAlt = null;
      }
    });
    _tail = next.catchError((Object _) {});
    return next;
  }

  Future<void> init() => _run('init', _init);

  Future<void> _init() async {
    _ready = false;
    _imageSignatures.clear();
    _placePins.clear();
    _lastPeople = _lastMeetups = _lastRoute = _lastPlace = _lastPlaces = _lastAlt = null;
    _stopAnimations();
    _shown = {};
    const empty = {'type': 'FeatureCollection', 'features': <dynamic>[]};
    await controller.addImage(meetupPinImage, await AvatarRenderer.renderMeetupPin());

    // Alternatif rotalar (gri), seçili rotanın altında.
    await controller.addGeoJsonSource(altRouteSource, empty);
    await controller.addLineLayer(
      altRouteSource,
      altRouteLayer,
      const LineLayerProperties(
        lineColor: '#B9AFC6',
        lineWidth: 5,
        lineOpacity: 0.85,
        lineCap: 'round',
        lineJoin: 'round',
      ),
      enableInteraction: false,
    );

    await controller.addGeoJsonSource(routeSource, empty);
    await controller.addLineLayer(
      routeSource,
      routeCasingLayer,
      const LineLayerProperties(
        lineColor: '#FFFFFF',
        lineWidth: 10,
        lineCap: 'round',
        lineJoin: 'round',
      ),
      enableInteraction: false,
    );
    await controller.addLineLayer(
      routeSource,
      routeLayer,
      const LineLayerProperties(
        lineColor: '#FF8FAB',
        lineWidth: 6,
        lineCap: 'round',
        lineJoin: 'round',
      ),
      enableInteraction: false,
    );

    await controller.addGeoJsonSource(meetupSource, empty);
    await controller.addSymbolLayer(
      meetupSource,
      meetupLayer,
      const SymbolLayerProperties(
        iconImage: meetupPinImage,
        iconSize: 0.7,
        iconAnchor: 'bottom',
        iconAllowOverlap: true,
        textField: ['get', 'title'],
        textFont: ['Noto Sans Bold'],
        textSize: 12,
        textOffset: [0, 0.4],
        textAnchor: 'top',
        textColor: '#C2416B',
        textHaloColor: '#FFFFFF',
        textHaloWidth: 1.5,
        textAllowOverlap: false,
        // Başlık başka bir yazıyla/iğneyle çakışırsa sadece başlık gizlensin;
        // iğne her zaman görünsün. (Varsayılanda MapLibre başlığı sığmayan
        // sembolün ikonunu da gizler: yan yana iki buluşmadan biri, ya da
        // bir arkadaşın adının yanındaki iğne haritadan kayboluyordu.)
        textOptional: true,
      ),
    );

    // Aramanın bütün sonuçları ("Haritada göster", D121): küçük iğneler,
    // dokununca yer kartı. Seçilen yerin büyük iğnesinin altında.
    await controller.addGeoJsonSource(placesSource, empty);
    await controller.addSymbolLayer(
      placesSource,
      placesLayer,
      const SymbolLayerProperties(
        // Yer iğnesi: kare + kategori simgesi (D125).
        iconImage: ['get', 'icon'],
        iconSize: 0.55,
        iconAnchor: 'bottom',
        iconAllowOverlap: true,
        iconIgnorePlacement: true,
        textField: ['get', 'title'],
        textFont: ['Noto Sans Bold'],
        textSize: 11,
        textOffset: [0, 0.3],
        textAnchor: 'top',
        textColor: '#5B4B8A',
        textHaloColor: '#FFFFFF',
        textHaloWidth: 1.4,
        textOptional: true,
      ),
    );

    // Aranıp seçilen yer, adıyla: kare iğne + kategori simgesi (D125); buluşma
    // iğnesi damla.
    await controller.addGeoJsonSource(placeSource, empty);
    await controller.addSymbolLayer(
      placeSource,
      placeLayer,
      const SymbolLayerProperties(
        iconImage: ['get', 'icon'],
        iconSize: 0.8,
        iconAnchor: 'bottom',
        iconAllowOverlap: true,
        iconIgnorePlacement: true,
        textField: ['get', 'title'],
        textFont: ['Noto Sans Bold'],
        textSize: 13,
        textOffset: [0, 0.4],
        textAnchor: 'top',
        textColor: '#5B4B8A',
        textHaloColor: '#FFFFFF',
        textHaloWidth: 1.6,
        textOptional: true,
      ),
      enableInteraction: false,
    );

    await controller.addGeoJsonSource(peopleSource, empty);
    // Yalnız semt paylaşan arkadaşın alanı (D110): haritada gerçek
    // büyüklüğüyle, avatarın altında. Yarıçap metre değil piksel istediği için
    // her özellik zoom 0'daki piksel karşılığını (`r0`) taşır; zoom başına iki
    // katına çıkar.
    await controller.addCircleLayer(
      peopleSource,
      approxLayer,
      const CircleLayerProperties(
        circleRadius: [
          'interpolate', ['exponential', 2], ['zoom'],
          0, ['get', 'r0'],
          22, ['*', ['get', 'r0'], 4194304],
        ],
        circleColor: ['get', 'area'],
        circleOpacity: 0.22,
        circleStrokeColor: ['get', 'area'],
        circleStrokeWidth: 2,
        circleStrokeOpacity: 0.6,
        circlePitchAlignment: 'map',
        circlePitchScale: 'map',
      ),
      filter: ['==', ['get', 'approx'], true],
      enableInteraction: false,
    );
    // Nabız dalgası (D132): avatarın sivri ucunda (konumun tam yeri),
    // kişinin renginde, yere yatık halka. Yarıçap ve saydamlık her karede
    // özellik olarak gelir ('pr', 'po').
    await controller.addCircleLayer(
      peopleSource,
      pulseLayer,
      const CircleLayerProperties(
        circleRadius: ['get', 'pr'],
        circleColor: ['get', 'pc'],
        circleOpacity: ['*', 0.3, ['get', 'po']],
        circleStrokeColor: ['get', 'pc'],
        circleStrokeWidth: 2,
        circleStrokeOpacity: ['get', 'po'],
        circlePitchAlignment: 'map',
      ),
      filter: ['all', ['has', 'pr'], ['!', ['has', 'hide']]],
      enableInteraction: false,
    );
    await controller.addSymbolLayer(
      peopleSource,
      peopleLayer,
      const SymbolLayerProperties(
        // 128 px'lik avatar ≈ 37 dp (Zenly'deki gibi belirgin, parmakla
        // rahat dokunulur).
        iconImage: ['get', 'icon'],
        // Dokunulan avatar zıplarken 's' çarpanı (D128).
        iconSize: ['*', 0.75, ['coalesce', ['get', 's'], 1]],
        iconAnchor: 'bottom',
        iconAllowOverlap: true,
        iconIgnorePlacement: true,
        symbolSortKey: ['get', 'sort'],
        textField: ['get', 'name'],
        textFont: ['Noto Sans Bold'],
        textSize: 12,
        textOffset: [0, 0.3],
        textAnchor: 'top',
        textColor: '#4A3F55',
        textHaloColor: '#FFFFFF',
        textHaloWidth: 1.6,
        textOptional: true,
      ),
      // Kümede önderin arkasında kalanlar çizilmez (D123); yalnız semt
      // dairesi (yukarıdaki katman) yine çizilir.
      filter: ['!', ['has', 'hide']],
    );
    // Hareket ederken kendi konumumda gidilen yöne bakan ok (D126): avatarın
    // sivri ucunda, haritayla döner.
    await controller.addSymbolLayer(
      peopleSource,
      headingLayer,
      const SymbolLayerProperties(
        iconImage: ['get', 'arrow'],
        iconSize: 0.6,
        iconRotate: ['get', 'heading'],
        iconRotationAlignment: 'map',
        iconPitchAlignment: 'map',
        iconAllowOverlap: true,
        iconIgnorePlacement: true,
      ),
      filter: ['has', 'heading'],
      enableInteraction: false,
    );
    _ready = true;
  }

  Future<void> setPeople(List<PersonMarker> people) =>
      _run('setPeople', () => _setPeople(people));

  Future<void> _setPeople(List<PersonMarker> people) async {
    if (!_ready) return;
    final previous = _targets;
    final targets = {for (final p in people) p.user.uid: p.point};
    final clusters = _computeClusters(people, targets);
    await _ensureImages(people, clusters);
    _peopleGen++;
    _targets = targets;
    _applyClusters(clusters);
    final from = <String, GeoPoint>{};
    if (animateMoves) {
      // Kayma, ekranda o an çizilen yerden başlar (önceki kayma yarıdaysa
      // oradan devam eder, geri sıçramaz).
      for (final p in people) {
        final cur = _shown[p.user.uid];
        if (cur == null) continue;
        final d = haversineMeters(cur, p.point);
        if (d > 0.5 && d < _maxSlideMeters) from[p.user.uid] = cur;
      }
    }
    _people = people;
    // Dalga: hareket eden, yeri gerçekten değişen arkadaş (yalnız semtte
    // ve kümede saklıyken değil; kendi avatarımda ok var, D126).
    final pulses = [
      if (animateMoves)
        for (final p in people)
          if (p.moving && !p.isMe && !p.approx && !_hidden.contains(p.user.uid))
            if (previous[p.user.uid] case final old?)
              if (haversineMeters(old, p.point) > 0.5) p.user.uid,
    ];
    _pulseStart.removeWhere((uid, _) => !targets.containsKey(uid));
    _pulse.removeWhere((uid, _) => !targets.containsKey(uid));
    if (from.isEmpty) {
      _stopSlide();
      _shown = targets;
      _startPulses(pulses);
      await _sendPeople(_peopleCollection(people, targets));
      return;
    }
    _from = {for (final e in targets.entries) e.key: from[e.key] ?? e.value};
    _to = targets;
    _shown = Map.of(_from);
    _sliding = true;
    _animStart = null;
    _startPulses(pulses);
    _frameCallback ??= SchedulerBinding.instance.scheduleFrameCallback(_frame);
  }

  /// Dalgalar bir sonraki karede baştan başlar.
  void _startPulses(List<String> uids) {
    if (uids.isEmpty) return;
    for (final uid in uids) {
      _pulseStart[uid] = null;
    }
    _frameCallback ??= SchedulerBinding.instance.scheduleFrameCallback(_frame);
  }

  /// Haritada dokunulan avatar hafifçe zıplar (§4.7, D128). Hareket
  /// azaltma açıkken ([animateMoves] kapalı) ya da kişi haritada yoksa bir
  /// şey yapmaz. Kümede saklı biri için önder zıplar.
  void bounce(String uid) {
    if (!animateMoves || !ready) return;
    final leader = _hidden.contains(uid)
        ? _clusters.entries.firstWhere((e) => e.value.contains(uid)).key
        : uid;
    // Aynı dokunuş iki olay olarak gelebilir: zıplama baştan başlamasın.
    if (!_targets.containsKey(leader) || _bounceUid == leader) return;
    _bounceUid = leader;
    _bounceStart = null;
    _bounceScale = 1;
    _frameCallback ??= SchedulerBinding.instance.scheduleFrameCallback(_frame);
  }

  /// Avatar görselleri (kümede önderin "+2"li görseli dahil) haritada yoksa
  /// ya da değiştiyse eklenir.
  Future<void> _ensureImages(
    List<PersonMarker> people,
    Map<String, List<String>> clusters,
  ) async {
    for (final p in people) {
      if (p.heading != null) {
        final id = _arrowIdFor(p.ring);
        if (_imageSignatures[id] != id) {
          _imageSignatures[id] = id;
          await controller.addImage(id, await AvatarRenderer.renderHeadingArrow(p.ring));
        }
      }
      final more = (clusters[p.user.uid]?.length ?? 1) - 1;
      for (final m in {0, more}) {
        final id = _imageIdFor(p, m);
        final sig = m == 0 ? p.imageSignature : '${p.imageSignature}|+$m';
        if (_imageSignatures[id] == sig) continue;
        _imageSignatures[id] = sig;
        await controller.addImage(
          id,
          await AvatarRenderer.render(
            p.user,
            faded: p.stale,
            highlight: p.isMe,
            highlightColor: p.ring,
            badge: p.statusEmoji,
            more: m,
            baseRing: p.baseRing,
          ),
        );
      }
    }
  }

  static String _arrowIdFor(Color c) =>
      'heading-arrow-${c.toARGB32().toRadixString(16)}';

  static String _imageIdFor(PersonMarker p, int more) =>
      more == 0 ? p.imageId : '${p.imageId}-more$more';

  /// Kümeleri hesaplar (D123). Kendi avatarım kümeye girmez, hep görünür.
  /// Önder önceliği: konumu taze olan, sonra ada göre; böylece aynı küme her
  /// güncellemede aynı kişinin avatarıyla görünür.
  Map<String, List<String>> _computeClusters(
    List<PersonMarker> people,
    Map<String, GeoPoint> at,
  ) {
    final zoom = _zoom;
    if (zoom == null) return const {};
    final friends = [for (final p in people) if (!p.isMe) p]
      ..sort((a, b) {
        if (a.stale != b.stale) return a.stale ? 1 : -1;
        final n = a.user.displayName.toLowerCase().compareTo(b.user.displayName.toLowerCase());
        return n != 0 ? n : a.user.uid.compareTo(b.user.uid);
      });
    return AvatarClusters.compute(
      [for (final p in friends) (uid: p.user.uid, point: at[p.user.uid]!)],
      zoom,
    );
  }

  void _applyClusters(Map<String, List<String>> clusters) {
    _clusters = clusters;
    _hidden = {for (final m in clusters.values) ...m.skip(1)};
  }

  static bool _sameClusters(Map<String, List<String>> a, Map<String, List<String>> b) =>
      a.length == b.length &&
      a.entries.every((e) => listEquals(e.value, b[e.key]));

  /// Kamera durunca ekran verir: zoom değiştiyse kümeler yeniden hesaplanır
  /// (D123).
  Future<void> setZoom(double zoom) => _run('setZoom', () async {
        if (_zoom != null && (zoom - _zoom!).abs() < 0.01) return;
        _zoom = zoom;
        if (!_ready) return;
        final clusters = _computeClusters(_people, _targets);
        if (_sameClusters(clusters, _clusters)) return;
        await _ensureImages(_people, clusters);
        _applyClusters(clusters);
        // Kayma sürüyorsa sonraki kareler yeni kümelerle gider.
        if (_frameCallback != null) return;
        await _sendPeople(_peopleCollection(_people, _shown));
      });

  /// [uid] bir kümenin önderiyse üyeleri ve konumları (önder başta), yoksa
  /// null.
  List<({String uid, GeoPoint point})>? clusterAt(String uid) {
    final m = _clusters[uid];
    if (m == null) return null;
    return [
      for (final u in m)
        if (_targets[u] case final p?) (uid: u, point: p),
    ];
  }

  /// Kayma (D107), zıplama (D128) ve dalga (D132) karesi: üçü aynı GeoJSON
  /// gönderimini paylaşır.
  void _frame(Duration now) {
    _frameCallback = null;
    if (_disposed || !_ready) return;
    var animating = false;
    if (_sliding) {
      _animStart ??= now;
      final t =
          ((now - _animStart!).inMicroseconds / moveDuration.inMicroseconds).clamp(0.0, 1.0);
      if (t >= 1) {
        _sliding = false;
        _animStart = null;
        _shown = Map.of(_to);
      } else {
        animating = true;
        final e = Curves.easeInOut.transform(t);
        _shown = {
          for (final uid in _to.keys)
            uid: GeoPoint(
              _from[uid]!.lat + (_to[uid]!.lat - _from[uid]!.lat) * e,
              _from[uid]!.lng + (_to[uid]!.lng - _from[uid]!.lng) * e,
            ),
        };
      }
    }
    if (_bounceUid != null) {
      _bounceStart ??= now;
      final p = (now - _bounceStart!).inMicroseconds / bounceDuration.inMicroseconds;
      if (p >= 1) {
        _bounceUid = null;
        _bounceStart = null;
        _bounceScale = 1;
      } else {
        animating = true;
        _bounceScale = avatarPop(p);
      }
    }
    for (final uid in _pulseStart.keys.toList()) {
      final start = _pulseStart[uid] ?? now;
      _pulseStart[uid] = start;
      final p = (now - start).inMicroseconds / pulseDuration.inMicroseconds;
      if (p >= 1) {
        _pulseStart.remove(uid);
        _pulse.remove(uid);
      } else {
        animating = true;
        _pulse[uid] = p;
      }
    }
    if (!animating) {
      // Son kare her zaman gönderilir (sırayla, yeni bir güncellemeden önce).
      _lastFrameSent = null;
      final fc = _peopleCollection(_people, _shown);
      final gen = _peopleGen;
      _run('anim-end', () => gen == _peopleGen ? _sendPeople(fc) : Future<void>.value());
      return;
    }
    // Önceki kare hâlâ yerel haritaya gidiyorsa ya da çok yeniyse bu kare
    // atlanır: yavaş cihazda kuyruk birikmez.
    final last = _lastFrameSent;
    if (!_frameInFlight && (last == null || now - last >= _frameGap)) {
      _lastFrameSent = now;
      _frameInFlight = true;
      final fc = _peopleCollection(_people, _shown);
      final gen = _peopleGen;
      _run('anim', () => gen == _peopleGen ? _sendPeople(fc) : Future<void>.value())
          .whenComplete(() => _frameInFlight = false)
          .ignore();
    }
    _frameCallback = SchedulerBinding.instance.scheduleFrameCallback(_frame);
  }

  Map<String, dynamic> _peopleCollection(
    List<PersonMarker> people,
    Map<String, GeoPoint> at,
  ) =>
      {
        'type': 'FeatureCollection',
        'features': [
          for (final p in people)
            {
              'type': 'Feature',
              'id': p.user.uid,
              'properties': {
                'uid': p.user.uid,
                'icon': _imageIdFor(p, (_clusters[p.user.uid]?.length ?? 1) - 1),
                'name': p.isMe ? '' : p.user.displayName.split(' ').first,
                // Kendi avatarım en üstte, sonra kümeler (D123).
                'sort': p.isMe ? 1 : (_clusters.containsKey(p.user.uid) ? 0.5 : 0),
                if (_hidden.contains(p.user.uid)) 'hide': true,
                if (p.user.uid == _bounceUid && _bounceScale != 1) 's': _bounceScale,
                if (_pulse[p.user.uid] case final t?) ...{
                  'pr': pulseRadius(t),
                  'po': pulseOpacity(t),
                  'pc': _hex(p.user.colorValue ?? pastelColorFor(p.user.uid).toARGB32()),
                },
                if (_clusters[p.user.uid] case final m?) 'more': m.length - 1,
                if (p.heading case final h?) ...{
                  'heading': (h % 360 + 360) % 360,
                  'arrow': _arrowIdFor(p.ring),
                },
                if (p.approx) ...{
                  'approx': true,
                  'r0': approxRadiusAtZoom0(at[p.user.uid]!.lat),
                  'area': _hex(p.user.colorValue ?? pastelColorFor(p.user.uid).toARGB32()),
                },
              },
              'geometry': {
                'type': 'Point',
                'coordinates': [at[p.user.uid]!.lng, at[p.user.uid]!.lat],
              },
            },
        ],
      };

  /// Dalganın yarıçapı (dp): 8'den 30'a, sona doğru yavaşlayarak.
  @visibleForTesting
  static double pulseRadius(double t) => 8 + 22 * Curves.easeOutCubic.transform(t.clamp(0, 1));

  /// Dalganın saydamlığı: 0,6'dan sıfıra.
  @visibleForTesting
  static double pulseOpacity(double t) => 0.6 * (1 - t.clamp(0.0, 1.0));

  /// [ApproxGrid.displayRadiusM]'nin zoom 0'daki piksel karşılığı (512 px'lik
  /// dünya, enleme göre küçülen metre/piksel).
  @visibleForTesting
  static double approxRadiusAtZoom0(double lat) {
    const metersPerPixelZ0 = 40075016.686 / 512;
    final c = math.max(0.01, math.cos(lat * math.pi / 180));
    return ApproxGrid.displayRadiusM / (metersPerPixelZ0 * c);
  }

  static String _hex(int argb) =>
      '#${(argb & 0xFFFFFF).toRadixString(16).padLeft(6, '0').toUpperCase()}';

  Future<void> _sendPeople(Map<String, dynamic> fc) async {
    if (!_ready) return;
    final json = jsonEncode(fc);
    if (json == _lastPeople) return;
    _lastPeople = json;
    await controller.setGeoJsonSource(peopleSource, fc);
  }

  Future<void> setMeetups(List<MeetupMarker> meetups) =>
      _run('setMeetups', () => _setMeetups(meetups));

  Future<void> _setMeetups(List<MeetupMarker> meetups) async {
    if (!_ready) return;
    final fc = {
      'type': 'FeatureCollection',
      'features': [
        for (final m in meetups)
          {
            'type': 'Feature',
            'id': m.id,
            'properties': {'meetupId': m.id, 'title': m.title},
            'geometry': {
              'type': 'Point',
              'coordinates': [m.point.lng, m.point.lat],
            },
          },
      ],
    };
    final json = jsonEncode(fc);
    if (json == _lastMeetups) return;
    _lastMeetups = json;
    await controller.setGeoJsonSource(meetupSource, fc);
  }

  Future<void> _ensurePlacePin(String emoji) async {
    final id = placePinImage(emoji);
    if (_placePins.contains(id)) return;
    await controller.addImage(id, await AvatarRenderer.renderPlacePin(emoji));
    _placePins.add(id);
  }

  /// Aranıp seçilen yeri gösterir (null: kaldırır). [emoji]: iğnedeki
  /// kategori simgesi (D125).
  Future<void> setPlace(GeoPoint? point, {String title = '', String emoji = '📍'}) =>
      _run('setPlace', () async {
        if (!_ready) return;
        if (point != null) await _ensurePlacePin(emoji);
        final fc = {
          'type': 'FeatureCollection',
          'features': [
            if (point != null)
              {
                'type': 'Feature',
                'properties': {'title': title, 'icon': placePinImage(emoji)},
                'geometry': {
                  'type': 'Point',
                  'coordinates': [point.lng, point.lat],
                },
              },
          ],
        };
        final json = jsonEncode(fc);
        if (json == _lastPlace) return;
        _lastPlace = json;
        await controller.setGeoJsonSource(placeSource, fc);
      });

  String? _lastPlaces;

  /// Aramanın bütün sonuçları (D121); boş liste kaldırır. Özellik kimliği
  /// listedeki sıra: dokunulunca hangi yerin kartı açılacağı.
  Future<void> setPlaces(List<({GeoPoint point, String title, String emoji})> places) =>
      _run('setPlaces', () async {
        if (!_ready) return;
        for (final e in {for (final p in places) p.emoji}) {
          await _ensurePlacePin(e);
        }
        final fc = {
          'type': 'FeatureCollection',
          'features': [
            for (final (i, p) in places.indexed)
              {
                'type': 'Feature',
                'id': i,
                'properties': {
                  'placeIndex': i,
                  'title': p.title,
                  'icon': placePinImage(p.emoji),
                },
                'geometry': {
                  'type': 'Point',
                  'coordinates': [p.point.lng, p.point.lat],
                },
              },
          ],
        };
        final json = jsonEncode(fc);
        if (json == _lastPlaces) return;
        _lastPlaces = json;
        await controller.setGeoJsonSource(placesSource, fc);
      });

  /// Seçilmemiş alternatif rotalar (gri çizgiler).
  Future<void> setAlternativeRoutes(List<List<GeoPoint>> routes) =>
      _run('setAlternativeRoutes', () async {
        if (!_ready) return;
        final fc = {
          'type': 'FeatureCollection',
          'features': [
            for (final r in routes)
              if (r.length >= 2)
                {
                  'type': 'Feature',
                  'properties': <String, dynamic>{},
                  'geometry': {
                    'type': 'LineString',
                    'coordinates': [for (final p in r) [p.lng, p.lat]],
                  },
                },
          ],
        };
        final json = jsonEncode(fc);
        if (json == _lastAlt) return;
        _lastAlt = json;
        await controller.setGeoJsonSource(altRouteSource, fc);
      });

  Future<void> setRoute(List<GeoPoint>? points, {bool dashed = false}) =>
      _run('setRoute', () => _setRoute(points, dashed: dashed));

  Future<void> _setRoute(List<GeoPoint>? points, {bool dashed = false}) async {
    if (!_ready) return;
    final fc = {
      'type': 'FeatureCollection',
      'features': [
        if (points != null && points.length >= 2)
          {
            'type': 'Feature',
            'properties': <String, dynamic>{},
            'geometry': {
              'type': 'LineString',
              'coordinates': [for (final p in points) [p.lng, p.lat]],
            },
          },
      ],
    };
    final json = jsonEncode(fc) + dashed.toString();
    if (json == _lastRoute) return;
    _lastRoute = json;
    await controller.setGeoJsonSource(routeSource, fc);
    await controller.setLayerProperties(
      routeLayer,
      LineLayerProperties(
        lineDasharray: dashed ? [1.5, 1.5] : [1, 0],
        lineColor: '#FF8FAB',
        lineWidth: 6,
        lineCap: 'round',
        lineJoin: 'round',
      ),
    );
  }

  /// Temada 3B bina yok (Yüksek kontrast, D113): yürüyüşte de düz binalar.
  bool flatBuildings = false;

  /// 2D ↔ 3D bina görünümü.
  Future<void> setBuildings3d(bool want) => _run('setBuildings3d', () async {
        final on = want && !flatBuildings;
        await controller.setLayerVisibility(MapStyleBuilder.building3dLayer, on);
        await controller.setLayerVisibility(MapStyleBuilder.buildingGhslLayer, on);
        await controller.setLayerVisibility(MapStyleBuilder.building2dLayer, !on);
      });

  /// GHSL ile yükseltilmiş binalar (D54). Boş liste katmanı temizler.
  Future<void> setTallerBuildings(List<Map<String, dynamic>> features) =>
      _run('setTallerBuildings', () async {
        if (!_ready) return;
        await controller.setGeoJsonSource(MapStyleBuilder.buildingGhslSource, {
          'type': 'FeatureCollection',
          'features': features,
        });
      });

  /// Ekranın [rect] bölümünde çizilen, yüksekliği bilinmeyen binalar.
  Future<List<dynamic>> unknownHeightBuildings(Rect rect) async {
    if (!ready) return const [];
    try {
      return await controller.queryRenderedFeaturesInRect(
        rect,
        [MapStyleBuilder.building3dLayer],
        jsonEncode(MapStyleBuilder.unknownHeightFilter),
      );
    } on PlatformException catch (e) {
      debugPrint('MapLayers.unknownHeightBuildings: ${e.code} ${e.message}');
      return const [];
    }
  }

  /// Tıklanan noktadaki kişi/buluşmayı bulur.
  Future<({String? uid, String? meetupId, int? placeIndex})> hitTest(
    math.Point<double> point,
  ) async {
    const none = (uid: null, meetupId: null, placeIndex: null);
    if (_disposed) return none;
    try {
      final features = await controller.queryRenderedFeatures(
        point,
        [peopleLayer, meetupLayer, placesLayer],
        null,
      );
      for (final f in features) {
        final props = (f is Map ? f['properties'] : null) as Map?;
        if (props == null) continue;
        if (props['uid'] != null) {
          return (uid: props['uid'] as String, meetupId: null, placeIndex: null);
        }
        if (props['meetupId'] != null) {
          return (uid: null, meetupId: props['meetupId'] as String, placeIndex: null);
        }
        if (props['placeIndex'] case final num i) {
          return (uid: null, meetupId: null, placeIndex: i.toInt());
        }
      }
    } catch (_) {}
    return none;
  }
}
