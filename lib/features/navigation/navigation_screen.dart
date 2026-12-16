import 'dart:async';
import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';
import 'package:flutter/services.dart' show HapticFeedback;
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart' show NumberFormat;
import 'package:maplibre_gl/maplibre_gl.dart';

import '../../app.dart';
import '../../core/device/speech.dart';
import '../../core/geo/geo.dart';
import '../../core/map_style/map_theme.dart';
import '../../core/navigation/navigation_session.dart';
import '../../core/navigation/voice_guide.dart';
import '../../core/places/external_maps.dart';
import '../../core/places/place.dart';
import '../../core/routing/route_service.dart';
import '../../data/models/meetup.dart';
import '../../state/app_lifecycle.dart';
import '../../state/frequent_places.dart';
import '../../state/location_tracker.dart';
import '../../state/meetup_reporter.dart';
import '../../state/map_theme_provider.dart';
import '../../state/providers.dart';
import '../../state/settings_controller.dart';
import '../../theme/motion.dart';
import '../../widgets/avatar_renderer.dart';
import '../../widgets/time_format.dart';
import '../map/android_map_view.dart';
import '../map/map_layers.dart';

/// Uygulamadan ÇIKMADAN yol tarifi. Hedef bir arkadaş (canlı konum), bir
/// buluşma noktası ya da aranıp bulunan herhangi bir yer olabilir.
/// Yürüyüş/araç seçenekleri, alternatif rotalar ve adımlar uygulama içinde;
/// toplu taşıma Google Maps'te (D52).
class NavigationScreen extends ConsumerStatefulWidget {
  const NavigationScreen.friend({super.key, required String uid})
      : friendUid = uid,
        meetupId = null,
        place = null;

  const NavigationScreen.meetup({super.key, required String id})
      : meetupId = id,
        friendUid = null,
        place = null;

  const NavigationScreen.place({super.key, required Place this.place})
      : friendUid = null,
        meetupId = null;

  final String? friendUid;
  final String? meetupId;
  final Place? place;

  @override
  ConsumerState<NavigationScreen> createState() => NavigationScreenState();
}

class NavigationScreenState extends ConsumerState<NavigationScreen> {
  late final NavigationSession _session;
  StreamSubscription<NavigationSnapshot>? _sub;
  NavigationSnapshot _snap = const NavigationSnapshot();
  MapLibreMapController? _controller;
  MapLayers? _layers;

  @visibleForTesting
  MapLibreMapController? get debugController => _controller;

  @visibleForTesting
  MapLayers? get debugLayers => _layers;

  @visibleForTesting
  NavigationSnapshot get debugSnapshot => _snap;
  bool _followMe = true;

  /// Canlı yönlendirme (D147): önizlemede "Başlat" ile açılır, "Bitir" ile
  /// önizlemeye dönülür (rota ekranda kalır). Açıkken kamera beni yakından,
  /// gidiş yönüne dönük izler; konum her saniye alınır; ekran kararmaz.
  bool _active = false;

  @visibleForTesting
  bool get debugActive => _active;

  late final LocationTracker _tracker;
  static const _screen = ScreenAwake();

  /// Bu yönlendirmede yürünen (tahmini adım için) ve son kamera yönü.
  double _walkedM = 0;
  GeoPoint? _lastWalkPoint;
  double? _bearing;

  @visibleForTesting
  double get debugWalkedM => _walkedM;

  /// Ekran görüntüsü testleri için: "Başlat"a dokunmuş gibi.
  @visibleForTesting
  void debugStartGuidance() => _startGuidance();

  /// Kamera kayarak mı gidiyor (sistemde "animasyonları kaldır" kapalıysa).
  bool _animateCamera = true;
  Timer? _progressTimer;

  /// Sesli yönlendirme (§5.13, D117).
  late final Speaker _speaker;
  late final VoiceGuide _voice;

  @override
  void initState() {
    super.initState();
    final mapMode = ref.read(settingsProvider).mapMode;
    _session = NavigationSession(
      routeService: ref.read(routeServiceProvider),
      mode: mapMode == MapMode.driving ? TravelMode.driving : TravelMode.walking,
    );
    _speaker = ref.read(speakerProvider);
    _tracker = ref.read(locationTrackerProvider.notifier);
    _voice = VoiceGuide(driving: _session.mode == TravelMode.driving);
    _sub = _session.stream.listen((s) {
      if (!mounted) return;
      if (_active) _countWalk(s.me);
      // Varış anı hissedilsin (§4.7, D100): yalnız "vardın"a geçişte bir kez.
      if (s.arrived && !_snap.arrived) unawaited(HapticFeedback.heavyImpact());
      setState(() => _snap = s);
      _syncMap();
      // Rotadan çıkınca yeniden hesaplandıysa sesle de söyle (D119).
      final reroutes = _session.offRouteReroutes;
      final rerouted = reroutes > _reroutesHeard;
      _reroutesHeard = reroutes;
      _announce(s, rerouted: rerouted);
    });
    _session.start();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      // En sık gidilen yer (D148): arama çubuğunda örnek yerine yazılır.
      if (widget.place case final p?) {
        ref.read(frequentPlacesProvider.notifier).record(p.name);
      }
      final me = ref.read(locationTrackerProvider).point;
      if (me != null) _session.updateMe(me);
      final t = _currentTarget();
      if (t != null) _session.updateTarget(t);
    });
    if (widget.meetupId != null) {
      ActiveMeetupNavigation.enter(widget.meetupId!);
      _progressTimer = Timer.periodic(
        const Duration(seconds: 30),
        (_) => _publishMeetupProgress(),
      );
    }
  }

  /// Duyurulmuş "rotadan çıkınca yeniden hesaplama" sayısı.
  int _reroutesHeard = 0;

  /// Ses açıksa, sıradaki talimat zamanı geldiyse söyle. [rerouted]: rotadan
  /// çıkıldı ve yeni rota geldi; "Rota yeniden hesaplandı" önce söylenir, aynı
  /// cümlede (ayrı söylense yeni talimat onu keserdi).
  void _announce(NavigationSnapshot s, {bool rerouted = false}) {
    if (!ref.read(settingsProvider).navVoice) return;
    final p = _voice.update(s);
    final l = context.l10n;
    final lang = context.lang;
    if (p == null) {
      if (rerouted) {
        _spoke = true;
        unawaited(_speaker.speak(l.voiceRerouted, lang: lang));
      }
      return;
    }
    String text;
    if (p.arrived) {
      text = l.voiceArrived;
    } else if (p.inMeters case final d?) {
      final spoken = VoiceGuide.spokenDistance(d);
      text = spoken.meters != null
          ? l.voiceInMeters('${spoken.meters}', p.instruction)
          : l.voiceInKm(
              lang.startsWith('tr')
                  ? spoken.km!.toStringAsFixed(1).replaceAll('.', ',')
                  : spoken.km!.toStringAsFixed(1),
              p.instruction,
            );
    } else {
      text = p.instruction;
    }
    if (rerouted) text = '${l.voiceRerouted} $text';
    _spoke = true;
    unawaited(_speaker.speak(text, lang: lang));
  }

  /// Bu ekranda hiç konuşuldu mu: kapanırken yalnız o zaman sustur.
  bool _spoke = false;

  /// Yürünen mesafe: GPS titremesi (3 m altı) ve sıçramalar (80 m üstü)
  /// sayılmaz.
  void _countWalk(GeoPoint? me) {
    if (me == null) return;
    final last = _lastWalkPoint;
    if (last == null) {
      _lastWalkPoint = me;
      return;
    }
    final d = haversineMeters(last, me);
    if (d < 3) return;
    if (d < 80) _walkedM += d;
    _lastWalkPoint = me;
  }

  void _startGuidance() {
    HapticFeedback.mediumImpact();
    setState(() {
      _active = true;
      _followMe = true;
      _walkedM = 0;
      _lastWalkPoint = _snap.me;
    });
    _tracker.setNavigating(true);
    unawaited(_screen.set(true));
    _voice.reset();
    _announce(_snap);
    _syncMap();
  }

  Future<void> _stopGuidance() async {
    HapticFeedback.selectionClick();
    setState(() => _active = false);
    _tracker.setNavigating(false);
    unawaited(_screen.set(false));
    if (_spoke) unawaited(_speaker.stop());
    // Rota ekranda kalır; kamera kuzeye döner ve bütün rotayı gösterir.
    await moveCameraTo(_controller, CameraUpdate.bearingTo(0), animate: false);
    if (!mounted) return;
    await _fitAll();
  }

  /// Canlı yönlendirmede kameranın yönü: hareket ederken telefonun gidiş
  /// yönü, dururken rotada 30 m ilerideki nokta (pusula titremesin).
  double _guidanceBearing(GeoPoint me, RouteResult? route) {
    final s = ref.read(locationTrackerProvider).me;
    if (s != null && s.speedMps >= 1.5 && s.heading > 0) return _bearing = s.heading;
    if (route != null && route.points.length >= 2) {
      final along = alongPolylineMeters(me, route.points);
      final ahead = pointAlongPolyline(route.points, along + 30);
      if (haversineMeters(me, ahead) > 5) return _bearing = bearingDegrees(me, ahead);
    }
    return _bearing ?? 0;
  }

  void _toggleVoice() {
    final on = !ref.read(settingsProvider).navVoice;
    HapticFeedback.selectionClick();
    ref.read(settingsProvider.notifier).setNavVoice(on);
    if (on) {
      // Açar açmaz sıradaki adım söylensin: çalıştığı duyulsun.
      _voice.reset();
      _announce(_snap);
    } else {
      unawaited(_speaker.stop());
    }
  }

  @override
  void dispose() {
    _sub?.cancel();
    if (_active) {
      // Sağlayıcı ağaç kapanırken değiştirilmez: bir sonraki turda.
      final tracker = _tracker;
      Future.microtask(() => tracker.setNavigating(false));
      unawaited(_screen.set(false));
    }
    if (_spoke) unawaited(_speaker.stop());
    _progressTimer?.cancel();
    if (widget.meetupId != null) ActiveMeetupNavigation.leave(widget.meetupId!);
    _layers?.dispose();
    _session.dispose();
    super.dispose();
  }

  GeoPoint? _currentTarget() {
    if (widget.place != null) return widget.place!.point;
    if (widget.friendUid != null) {
      return ref.read(friendViewProvider(widget.friendUid!))?.location?.point;
    }
    final m = _meetup();
    return m?.point;
  }

  Meetup? _meetup() {
    for (final m in ref.read(liveMeetupsProvider)) {
      if (m.id == widget.meetupId) return m;
    }
    return null;
  }

  MeetupProgress? _lastProgress;

  Future<void> _publishMeetupProgress() async {
    final uid = ref.read(currentUidProvider);
    final id = widget.meetupId;
    final s = _snap;
    if (uid == null || id == null || s.remainingM == null) return;
    final progress = MeetupProgress(
      distanceM: s.remainingM!,
      etaS: s.remainingS ?? 0,
      updatedAt: DateTime.now(),
      arrived: s.arrived,
    );
    if (!progress.worthPublishingAfter(_lastProgress)) return;
    // Gönderilmiş sayılır: çevrimdışıyken onay gelmez, beklenirse her konum
    // güncellemesi kuyruğa yeni bir yazım eklerdi (D142). Reddedilirse geri alınır.
    final previous = _lastProgress;
    _lastProgress = progress;
    try {
      await ref.read(meetupRepoProvider).publishProgress(id, uid, progress);
    } catch (_) {
      if (identical(_lastProgress, progress)) _lastProgress = previous;
    }
  }

  Future<void> _onStyleLoaded() async {
    final c = _controller;
    if (c == null || !mounted) return;
    _layers?.dispose();
    final layers = _layers = MapLayers(c)
      ..flatBuildings = MapPalette.of(ref.read(effectiveMapThemeProvider)).flatBuildings;
    await layers.init();
    await layers.setBuildings3d(_session.mode == TravelMode.walking);
    if (!mounted) return;
    await _syncMap();
    if (!mounted) return;
    await _fitAll();
  }

  /// Haritayı oturumun son durumuyla eşitler. Ekran her an kapanabilir;
  /// bu yüzden `ref` ile okunacak her şey ilk `await`ten önce okunur.
  /// Arka plandayken harita (rota, kamera) güncellenmez; dönünce bir kez
  /// eşitlenir (D60). Rota hesabı ve buluşma ilerlemesi sürer.
  bool _syncWhenVisible = false;

  Future<void> _syncMap() async {
    final layers = _layers;
    if (layers == null || !layers.ready || !mounted) return;
    if (!ref.read(appForegroundProvider)) {
      _syncWhenVisible = true;
      return;
    }
    final myProfile = ref.read(myProfileProvider).value;
    final me = _snap.me;
    final target = _snap.target;
    final people = <PersonMarker>[
      if (me != null && myProfile != null)
        PersonMarker(
          user: myProfile,
          point: me,
          isMe: true,
          ring: ref.read(settingsProvider).accent.color,
        ),
    ];
    if (widget.friendUid != null && target != null) {
      final u = ref.read(friendViewProvider(widget.friendUid!))?.user;
      if (u != null) people.add(PersonMarker(user: u, point: target));
    }
    final m = widget.meetupId != null ? _meetup() : null;
    final route = _snap.route;
    final follow = _followMe;
    final active = _active;
    final walking = _session.mode == TravelMode.walking;
    final bearing = active && me != null ? _guidanceBearing(me, route) : null;
    final place = widget.place;
    final alts = [
      for (var i = 0; i < _snap.alternatives.length; i++)
        if (i != _snap.routeIndex) _snap.alternatives[i].points,
    ];
    await layers.setPeople(people);
    await layers.setMeetups([
      if (m != null) MeetupMarker(id: m.id, title: m.title, point: m.point),
    ]);
    await layers.setPlace(
      place?.point,
      title: place?.name ?? '',
      emoji: place?.emoji ?? '📍',
    );
    await layers.setAlternativeRoutes(alts);
    await layers.setRoute(
      route == null ? null : [...route.points, ?target],
      dashed: route?.approximate ?? false,
    );
    if (follow && me != null && mounted) {
      await moveCameraTo(
        _controller,
        active
            ? CameraUpdate.newCameraPosition(CameraPosition(
                target: toLatLng(me),
                zoom: walking ? 18 : 17,
                tilt: walking ? 55 : 45,
                bearing: bearing ?? 0,
              ))
            : CameraUpdate.newLatLng(toLatLng(me)),
        animate: _animateCamera,
      );
    }
  }

  Future<void> _fitAll() async {
    final me = _snap.me;
    final t = _snap.target;
    if (me == null || t == null || !mounted) return;
    _followMe = false;
    final sw = LatLng(math.min(me.lat, t.lat), math.min(me.lng, t.lng));
    final ne = LatLng(math.max(me.lat, t.lat), math.max(me.lng, t.lng));
    await moveCameraTo(
      _controller,
      CameraUpdate.newLatLngBounds(
        LatLngBounds(southwest: sw, northeast: ne),
        left: 60,
        right: 60,
        top: 160,
        bottom: 260,
      ),
      animate: _animateCamera,
    );
  }

  Future<void> _setMode(TravelMode m) async {
    await _session.setMode(m);
    if (!mounted) return;
    await _layers?.setBuildings3d(m == TravelMode.walking);
    if (!mounted) return;
    await moveCameraTo(
      _controller,
      CameraUpdate.tiltTo(m == TravelMode.walking ? 55 : 0),
      animate: _animateCamera,
    );
    if (mounted) setState(() {});
  }

  /// Toplu taşıma: Google Maps'te metro/otobüs/vapur tarifi (D52).
  Future<void> _openTransit() async {
    final target = _snap.target ?? _currentTarget();
    if (target == null) return;
    final ok = await ExternalMaps.open(ExternalMaps.directions(
      origin: _snap.me,
      destination: target,
    ));
    if (!ok && mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(context.l10n.couldNotOpenMaps)),
      );
    }
  }

  void _showSteps() {
    final steps = _snap.route?.steps ?? const <RouteStep>[];
    showModalBottomSheet<void>(
      context: context,
      sheetAnimationStyle: sheetMotion(context),
      isScrollControlled: true,
      builder: (context) => _StepsSheet(steps: steps),
    );
  }

  @override
  Widget build(BuildContext context) {
    final l = context.l10n;
    // "Animasyonları kaldır" açıksa kamera kaymadan yeni yerine geçer (D108).
    _animateCamera = !MediaQuery.disableAnimationsOf(context);
    ref.listen(appForegroundProvider, (_, visible) {
      if (visible && _syncWhenVisible) {
        _syncWhenVisible = false;
        _syncMap();
      }
    });
    // Kendi konumum ve hedef değiştikçe oturumu besle.
    ref.listen(locationTrackerProvider.select((s) => s.point), (_, p) {
      if (p != null) _session.updateMe(p);
    });
    if (widget.friendUid != null) {
      ref.listen(friendViewProvider(widget.friendUid!), (_, v) {
        final p = v?.location?.point;
        if (p != null) _session.updateTarget(p);
      });
    } else if (widget.meetupId != null) {
      ref.listen(liveMeetupsProvider, (_, _) {
        final m = _meetup();
        if (m != null) _session.updateTarget(m.point);
      });
    }

    final name = widget.place?.name ??
        (widget.friendUid != null
            ? ref.watch(friendViewProvider(widget.friendUid!))?.user?.displayName ?? ''
            : _meetup()?.title ?? '');
    final targetUser = widget.friendUid != null
        ? ref.watch(friendViewProvider(widget.friendUid!))?.user
        : null;
    final style = ref.watch(mapStyleProvider);
    final start = _snap.me ??
        ref.read(locationTrackerProvider).point ??
        ref.read(backendProvider).seed?.center ??
        const GeoPoint(41.0082, 28.9784);

    // Denetimler haritanın koyuluğunu izler: Gece temasında koyu (D77, D88).
    return MapChromeTheme(
      dark: MapPalette.of(ref.watch(effectiveMapThemeProvider)).dark,
      // Yönlendirme sürerken geri: önce önizlemeye dön (D147).
      child: PopScope(
      canPop: !_active,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop && _active) _stopGuidance();
      },
      child: Scaffold(
      // Harita klavye yüzünden yeniden boyutlanmasın (bkz. HomeMapScreen).
      resizeToAvoidBottomInset: false,
      body: Stack(
        children: [
          MapLibreMap(
            // Android: Hybrid Composition (D36, D84).
            androidView: androidMapView(),
            styleString: style,
            initialCameraPosition: CameraPosition(
              target: toLatLng(start),
              zoom: 16,
              tilt: _session.mode == TravelMode.walking ? 55 : 0,
            ),
            onMapCreated: (c) => _controller = c,
            onStyleLoadedCallback: _onStyleLoaded,
            onCameraTrackingDismissed: () => _followMe = false,
            onMapClick: (_, _) => setState(() => _followMe = false),
            trackCameraPosition: true,
          ),
          SafeArea(
            child: Padding(
              padding: const EdgeInsets.all(12),
              child: LayoutBuilder(builder: (context, box) {
                final voiceOn = ref.watch(settingsProvider.select((s) => s.navVoice));
                final topBar = _active
                    ? _GuidanceBanner(
                        step: _snap.nextStep,
                        stepM: _snap.nextStepM,
                        fallback: l.navFollowRoute,
                        voice: voiceOn,
                        onVoice: _toggleVoice,
                      )
                    : _TopBar(
                  title: widget.place != null ? name : l.navTitle(name),
                  emoji: widget.place?.emoji,
                  avatar: targetUser,
                  step: _snap.nextStep,
                  stepM: _snap.nextStepM,
                  onClose: () => Navigator.of(context).pop(),
                  voice: voiceOn,
                  onVoice: _toggleVoice,
                );
                final approx = _snap.approximate
                    ? Padding(
                        padding: const EdgeInsets.only(top: 8),
                        child: _InfoChip(text: l.approximateRoute),
                      )
                    : null;
                final fit = FloatingActionButton.small(
                  heroTag: 'fit',
                  tooltip: l.showWholeRoute,
                  backgroundColor: mapChromeSurface(context),
                  onPressed: _fitAll,
                  child: const Icon(Icons.zoom_out_map),
                );
                final follow = FloatingActionButton.small(
                  heroTag: 'follow',
                  tooltip: l.myLocation,
                  backgroundColor: mapChromeSurface(context),
                  onPressed: () {
                    setState(() => _followMe = true);
                    _syncMap();
                  },
                  child: const Icon(Icons.my_location),
                );
                // Rotayı bırakıp haritada gezinince: yeniden ortala (D147).
                final recenter = _active && !_followMe
                    ? FilledButton.icon(
                        key: const Key('nav-recenter'),
                        onPressed: () {
                          setState(() => _followMe = true);
                          _syncMap();
                        },
                        icon: const Icon(Icons.navigation_rounded),
                        label: Text(l.navRecenter),
                      )
                    : null;
                final Widget panel = _active
                    ? _GuidancePanel(
                        snap: _snap,
                        mode: _session.mode,
                        walkedM: _walkedM,
                        onEnd: _stopGuidance,
                        onDone: () => Navigator.of(context).pop(),
                        onSteps: _showSteps,
                      )
                    : _BottomPanel(
                        snap: _snap,
                        mode: _session.mode,
                        onMode: _setMode,
                        onStart: _startGuidance,
                        onSelectRoute: (i) {
                          _session.selectRoute(i);
                        },
                        onTransit: _openTransit,
                        onSteps: _showSteps,
                      );
                // Yatay (araç tutucusu, D70): üst çubuk solda, panel sağ altta;
                // harita ortada görünür kalır. Panel sığmazsa yalnız kendi
                // alanında kayar (boş alan haritaya dokunmayı engellemez).
                if (box.maxWidth > box.maxHeight && box.maxWidth >= 600) {
                  final side = math.min(440.0, box.maxWidth * 0.5);
                  return Row(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            topBar,
                            ?approx,
                            const Spacer(),
                            Row(children: [
                              fit,
                              const SizedBox(width: 8),
                              if (!_active) follow,
                              ?recenter,
                            ]),
                          ],
                        ),
                      ),
                      const SizedBox(width: 12),
                      SizedBox(
                        width: side,
                        child: Align(
                          alignment: Alignment.bottomCenter,
                          child: SingleChildScrollView(child: panel),
                        ),
                      ),
                    ],
                  );
                }
                return Column(
                  children: [
                    topBar,
                    ?approx,
                    const Spacer(),
                    Row(
                      crossAxisAlignment: CrossAxisAlignment.end,
                      children: [
                        ?recenter,
                        const Spacer(),
                        Column(
                          mainAxisSize: MainAxisSize.min,
                          children: [fit, if (!_active) follow],
                        ),
                      ],
                    ),
                    const SizedBox(height: 8),
                    panel,
                  ],
                );
              }),
            ),
          ),
        ],
      ),
      ),
      ),
    );
  }
}

class _TopBar extends StatelessWidget {
  const _TopBar({
    required this.title,
    required this.onClose,
    required this.voice,
    required this.onVoice,
    this.avatar,
    this.step,
    this.stepM,
    this.emoji,
  });

  final String title;
  final VoidCallback onClose;
  final bool voice;
  final VoidCallback onVoice;
  final dynamic avatar;
  final RouteStep? step;
  final double? stepM;
  final String? emoji;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: mapChromeSurface(context),
      elevation: 3,
      borderRadius: BorderRadius.circular(24),
      child: Padding(
        padding: const EdgeInsets.fromLTRB(8, 8, 4, 8),
        child: Row(
          children: [
            IconButton(
              tooltip: MaterialLocalizations.of(context).backButtonTooltip,
              onPressed: onClose,
              icon: const Icon(Icons.arrow_back),
            ),
            if (avatar != null) UserAvatar(user: avatar, radius: 18),
            if (avatar == null)
              Text(emoji ?? '📍', style: const TextStyle(fontSize: 26)),
            const SizedBox(width: 10),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    title,
                    style: const TextStyle(fontWeight: FontWeight.w700),
                    overflow: TextOverflow.ellipsis,
                  ),
                  if (step case final s? when s.instruction.isNotEmpty)
                    // Sıradaki adım: ok, kalan uzaklık ve talimat (D119).
                    Row(
                      key: const Key('nav-next-step'),
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        if (maneuverIcon(s.maneuver) case final icon?)
                          Padding(
                            padding: const EdgeInsets.only(right: 4, top: 1),
                            child: Icon(icon, key: const Key('nav-maneuver'), size: 20),
                          ),
                        Expanded(
                          child: Text.rich(
                            TextSpan(children: [
                              if (stepM case final m?)
                                TextSpan(
                                  text: '${formatDistance(m, locale: context.lang)} · ',
                                  style: const TextStyle(fontWeight: FontWeight.w700),
                                ),
                              TextSpan(text: s.instruction),
                            ]),
                            style: Theme.of(context).textTheme.bodySmall,
                            maxLines: 2,
                            overflow: TextOverflow.ellipsis,
                          ),
                        ),
                      ],
                    ),
                ],
              ),
            ),
            // Sesli yönlendirme (D117): seçim hatırlanır.
            IconButton(
              key: const Key('nav-voice'),
              tooltip: voice ? context.l10n.navVoiceOn : context.l10n.navVoiceOff,
              isSelected: voice,
              onPressed: onVoice,
              icon: const Icon(Icons.volume_off_rounded),
              selectedIcon: const Icon(Icons.volume_up_rounded),
            ),
          ],
        ),
      ),
    );
  }
}

class _InfoChip extends StatelessWidget {
  const _InfoChip({required this.text});

  final String text;

  @override
  Widget build(BuildContext context) => Container(
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
        decoration: BoxDecoration(
          color: const Color(0xFFFFF3D6),
          borderRadius: BorderRadius.circular(16),
        ),
        // Pastel şerit: iki temada da koyu mürekkep (D88).
        child: Text(text, style: const TextStyle(fontSize: 12, color: AppColors.ink)),
      );
}

class _BottomPanel extends StatelessWidget {
  const _BottomPanel({
    required this.snap,
    required this.mode,
    required this.onMode,
    required this.onStart,
    required this.onSelectRoute,
    required this.onTransit,
    required this.onSteps,
  });

  final NavigationSnapshot snap;
  final TravelMode mode;
  final ValueChanged<TravelMode> onMode;
  final VoidCallback onStart;
  final ValueChanged<int> onSelectRoute;
  final VoidCallback onTransit;
  final VoidCallback onSteps;

  @override
  Widget build(BuildContext context) {
    final l = context.l10n;
    final lang = context.lang;
    Widget body;
    if (snap.arrived) {
      body = Text(
        '🎉 ${l.arrived}',
        style: Theme.of(context).textTheme.headlineSmall?.copyWith(
              fontWeight: FontWeight.w800,
            ),
      );
    } else if (snap.me == null || snap.target == null) {
      body = Text(snap.target == null && snap.me != null
          ? l.targetLocationUnknown
          : l.waitingLocation);
    } else {
      final eta = DateTime.now().add(
        Duration(seconds: (snap.remainingS ?? 0).round()),
      );
      body = Row(
        children: [
          Expanded(
            child: _Metric(
              label: l.remaining,
              value: formatDistance(snap.remainingM ?? 0, locale: lang),
              sub: mode == TravelMode.walking
                  ? l.approxSteps(formatSteps(snap.remainingM ?? 0, lang))
                  : null,
            ),
          ),
          Expanded(
            child: _Metric(
              label: l.eta,
              value: formatDuration(snap.remainingS ?? 0, locale: lang),
              sub: TimeOfDay.fromDateTime(eta).format(context),
            ),
          ),
        ],
      );
    }
    return Material(
      color: mapChromeSurface(context),
      elevation: 4,
      borderRadius: BorderRadius.circular(28),
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            body,
            if (snap.calculating)
              Padding(
                padding: const EdgeInsets.only(top: 8),
                child: Text(
                  l.recalculating,
                  style: Theme.of(context).textTheme.bodySmall,
                ),
              ),
            if (snap.alternatives.length > 1)
              Padding(
                padding: const EdgeInsets.only(top: 10),
                child: Wrap(
                  spacing: 6,
                  runSpacing: 4,
                  alignment: WrapAlignment.center,
                  children: [
                    for (var i = 0; i < snap.alternatives.length; i++)
                      ChoiceChip(
                        key: Key('route-option-$i'),
                        selected: i == snap.routeIndex,
                        onSelected: (_) => onSelectRoute(i),
                        label: Text(
                          '${i == 0 ? '⚡ ' : ''}'
                          '${formatDuration(snap.alternatives[i].durationS, locale: lang)}'
                          ' · ${formatDistance(snap.alternatives[i].distanceM, locale: lang)}',
                        ),
                        tooltip: i == 0 ? l.fastestRoute : null,
                      ),
                  ],
                ),
              ),
            const SizedBox(height: 12),
            Row(
              children: [
                Expanded(
                  child: SegmentedButton<TravelMode>(
                    showSelectedIcon: false,
                    segments: [
                      ButtonSegment(
                        value: TravelMode.walking,
                        icon: const Icon(Icons.directions_walk),
                        label: Text(l.walking),
                      ),
                      ButtonSegment(
                        value: TravelMode.driving,
                        icon: const Icon(Icons.directions_car),
                        label: Text(l.driving),
                      ),
                    ],
                    selected: {mode},
                    onSelectionChanged: (s) => onMode(s.first),
                  ),
                ),
                const SizedBox(width: 8),
                // Canlı yönlendirmeyi başlatır (D147); çıkış üstteki geri oku.
                FilledButton.icon(
                  key: const Key('nav-start'),
                  style: FilledButton.styleFrom(
                    backgroundColor: _guidanceColor,
                    foregroundColor: Colors.white,
                  ),
                  onPressed: snap.me != null && snap.target != null ? onStart : null,
                  icon: const Icon(Icons.navigation_rounded),
                  label: Text(l.navStart),
                ),
              ],
            ),
            Row(
              children: [
                Expanded(
                  child: TextButton.icon(
                    key: const Key('nav-transit'),
                    onPressed: onTransit,
                    icon: const Text('🚇'),
                    label: Text(
                      '${l.transitInGoogleMaps} · Google Maps',
                      overflow: TextOverflow.ellipsis,
                    ),
                  ),
                ),
                TextButton.icon(
                  key: const Key('nav-steps'),
                  onPressed: onSteps,
                  icon: const Icon(Icons.format_list_numbered_rounded),
                  label: Text(l.routeSteps),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

class _StepsSheet extends StatelessWidget {
  const _StepsSheet({required this.steps});

  final List<RouteStep> steps;

  @override
  Widget build(BuildContext context) {
    final l = context.l10n;
    final lang = context.lang;
    return SafeArea(
      child: ConstrainedBox(
        constraints: BoxConstraints(
          maxHeight: MediaQuery.of(context).size.height * 0.7,
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Padding(
              padding: const EdgeInsets.all(16),
              child: Text(
                l.routeSteps,
                style: Theme.of(context).textTheme.titleMedium,
              ),
            ),
            if (steps.isEmpty)
              Padding(
                padding: const EdgeInsets.fromLTRB(24, 0, 24, 24),
                child: Text(l.noRouteSteps, textAlign: TextAlign.center),
              )
            else
              Flexible(
                child: ListView.builder(
                  shrinkWrap: true,
                  itemCount: steps.length,
                  itemBuilder: (context, i) => ListTile(
                    dense: true,
                    // Adımın oku; bilinmiyorsa sıra numarası (D119).
                    leading: CircleAvatar(
                      radius: 14,
                      child: switch (maneuverIcon(steps[i].maneuver)) {
                        final icon? => Icon(icon, size: 18),
                        null => Text('${i + 1}'),
                      },
                    ),
                    title: Text(steps[i].instruction),
                    trailing: steps[i].distanceM > 0
                        ? Text(formatDistance(steps[i].distanceM, locale: lang))
                        : null,
                  ),
                ),
              ),
          ],
        ),
      ),
    );
  }
}

class _Metric extends StatelessWidget {
  const _Metric({required this.label, required this.value, this.sub});

  final String label;
  final String value;
  final String? sub;

  @override
  Widget build(BuildContext context) => Column(
        children: [
          Text(label, style: Theme.of(context).textTheme.labelMedium),
          Text(
            value,
            style: Theme.of(context).textTheme.headlineSmall?.copyWith(
                  fontWeight: FontWeight.w800,
                ),
          ),
          if (sub != null) Text(sub!, style: Theme.of(context).textTheme.bodySmall),
        ],
      );
}

/// Adımın oku (D119). Türkiye'de trafik sağdan: dönel kavşak saat yönünün
/// tersine, U dönüşü soldan. Bilinmeyen adımda ok yok.
IconData? maneuverIcon(Maneuver m) => switch (m) {
      Maneuver.left => Icons.turn_left,
      Maneuver.right => Icons.turn_right,
      Maneuver.sharpLeft => Icons.turn_sharp_left,
      Maneuver.sharpRight => Icons.turn_sharp_right,
      Maneuver.slightLeft => Icons.turn_slight_left,
      Maneuver.slightRight => Icons.turn_slight_right,
      Maneuver.straight => Icons.straight,
      Maneuver.keepLeft => Icons.fork_left,
      Maneuver.keepRight => Icons.fork_right,
      Maneuver.roundabout => Icons.roundabout_right,
      Maneuver.uTurn => Icons.u_turn_left,
      Maneuver.depart => Icons.navigation_outlined,
      Maneuver.arrive => Icons.flag_outlined,
      Maneuver.unknown => null,
    };

/// Canlı yönlendirme bandı ve "Başlat" düğmesi: koyu yeşil üstünde beyaz
/// yazı (kontrast 7:1 üstü), her temada aynı (D147).
const _guidanceColor = Color(0xFF1E6B57);

/// Mesafeden tahmini adım (D147): adım başına ~0,75 m. İzin gerektiren adım
/// sayar yerine; sayı "≈" ile tahmin olarak gösterilir.
String formatSteps(double meters, String lang) =>
    NumberFormat.decimalPattern(lang).format((meters / 0.75).round());

/// Canlı yönlendirmede üst bant: büyük ok, sıradaki adıma kalan uzaklık ve
/// talimat (D147).
class _GuidanceBanner extends StatelessWidget {
  const _GuidanceBanner({
    required this.step,
    required this.stepM,
    required this.fallback,
    required this.voice,
    required this.onVoice,
  });

  final RouteStep? step;
  final double? stepM;
  final String fallback;
  final bool voice;
  final VoidCallback onVoice;

  @override
  Widget build(BuildContext context) {
    final s = step;
    final instruction =
        s != null && s.instruction.isNotEmpty ? s.instruction : fallback;
    final icon = (s != null ? maneuverIcon(s.maneuver) : null) ?? Icons.navigation_rounded;
    const white = Colors.white;
    final text = Theme.of(context).textTheme;
    return Material(
      key: const Key('nav-banner'),
      color: _guidanceColor,
      elevation: 4,
      borderRadius: BorderRadius.circular(24),
      child: Padding(
        padding: const EdgeInsets.fromLTRB(16, 12, 4, 12),
        child: Row(
          children: [
            Icon(icon, key: const Key('nav-banner-icon'), size: 44, color: white),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  if (s != null && stepM != null)
                    Text(
                      formatDistance(stepM!, locale: context.lang),
                      style: text.headlineSmall?.copyWith(
                        color: white,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                  Text(
                    instruction,
                    style: text.titleMedium?.copyWith(color: white),
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                  ),
                ],
              ),
            ),
            IconButton(
              key: const Key('nav-voice'),
              tooltip: voice ? context.l10n.navVoiceOn : context.l10n.navVoiceOff,
              isSelected: voice,
              color: white,
              onPressed: onVoice,
              icon: const Icon(Icons.volume_off_rounded),
              selectedIcon: const Icon(Icons.volume_up_rounded),
            ),
          ],
        ),
      ),
    );
  }
}

/// Canlı yönlendirmede alt panel: kalan süre büyük, mesafe ve varış saati,
/// yürürken tahmini adım; "Bitir" önizlemeye döner (D147).
class _GuidancePanel extends StatelessWidget {
  const _GuidancePanel({
    required this.snap,
    required this.mode,
    required this.walkedM,
    required this.onEnd,
    required this.onDone,
    required this.onSteps,
  });

  final NavigationSnapshot snap;
  final TravelMode mode;
  final double walkedM;
  final VoidCallback onEnd;
  final VoidCallback onDone;
  final VoidCallback onSteps;

  @override
  Widget build(BuildContext context) {
    final l = context.l10n;
    final lang = context.lang;
    final text = Theme.of(context).textTheme;
    final walking = mode == TravelMode.walking;
    final walked = walking && walkedM >= 15
        ? Text(
            '👣 ${l.navWalkedSteps(formatSteps(walkedM, lang))}',
            key: const Key('nav-walked'),
            style: text.bodySmall,
          )
        : null;
    final Widget body;
    if (snap.arrived) {
      body = Row(
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  '🎉 ${l.arrived}',
                  style: text.headlineSmall?.copyWith(fontWeight: FontWeight.w800),
                ),
                ?walked,
              ],
            ),
          ),
          FilledButton(
            key: const Key('nav-done'),
            onPressed: onDone,
            child: Text(MaterialLocalizations.of(context).okButtonLabel),
          ),
        ],
      );
    } else {
      final remainingM = snap.remainingM ?? 0;
      final eta = DateTime.now().add(Duration(seconds: (snap.remainingS ?? 0).round()));
      body = Row(
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  formatDuration(snap.remainingS ?? 0, locale: lang),
                  style: text.headlineSmall?.copyWith(
                    fontWeight: FontWeight.w800,
                    color: Theme.of(context).brightness == Brightness.dark
                        ? const Color(0xFF7FD8B8)
                        : _guidanceColor,
                  ),
                ),
                Text(
                  [
                    formatDistance(remainingM, locale: lang),
                    TimeOfDay.fromDateTime(eta).format(context),
                    if (walking) l.approxSteps(formatSteps(remainingM, lang)),
                  ].join(' · '),
                  style: text.bodyMedium,
                ),
                ?walked,
              ],
            ),
          ),
          IconButton(
            key: const Key('nav-steps'),
            tooltip: l.routeSteps,
            onPressed: onSteps,
            icon: const Icon(Icons.format_list_numbered_rounded),
          ),
          const SizedBox(width: 4),
          FilledButton(
            key: const Key('nav-end'),
            style: FilledButton.styleFrom(
              backgroundColor: Theme.of(context).colorScheme.error,
              foregroundColor: Theme.of(context).colorScheme.onError,
            ),
            onPressed: onEnd,
            child: Text(l.endNavigation),
          ),
        ],
      );
    }
    return Material(
      color: mapChromeSurface(context),
      elevation: 4,
      borderRadius: BorderRadius.circular(28),
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            body,
            if (snap.calculating)
              Padding(
                padding: const EdgeInsets.only(top: 8),
                child: Text(l.recalculating, style: text.bodySmall),
              ),
          ],
        ),
      ),
    );
  }
}
