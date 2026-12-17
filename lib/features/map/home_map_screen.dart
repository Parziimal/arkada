import 'dart:async';
import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';
import 'package:flutter/services.dart' show HapticFeedback, rootBundle;
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:maplibre_gl/maplibre_gl.dart';

import '../../app.dart';
import '../../core/async/coalescing_runner.dart';
import '../../core/geo/avatar_clusters.dart';
import '../../core/geo/geo.dart';
import '../../core/location/motion.dart';
import '../../core/location/location_source.dart' show LocationAccess;
import '../../core/map_style/height_grid.dart';
import '../../core/map_style/map_style.dart';
import '../../core/places/external_maps.dart';
import '../../core/places/place.dart';
import '../../data/models/meetup.dart';
import '../../data/models/user_status.dart';
import '../../l10n/gen/app_localizations.dart';
import '../../state/frequent_places.dart';
import '../../state/app_lifecycle.dart';
import '../../state/circles.dart';
import '../../state/event_alerts.dart';
import '../../state/location_tracker.dart';
import '../../state/meetup_reporter.dart';
import '../../state/map_theme_provider.dart';
import '../../state/providers.dart';
import '../../state/offline_maps.dart';
import '../../state/settings_controller.dart';
import '../../theme/motion.dart';
import '../../widgets/avatar_renderer.dart';
import '../../widgets/time_format.dart';
import '../chat/direct_chat_screen.dart';
import '../friends/friend_sheet.dart';
import '../friends/friends_screen.dart';
import '../friends/invite_sheet.dart';
import '../meetups/create_meetup_sheet.dart';
import '../meetups/meetup_detail_screen.dart';
import '../meetups/meetups_screen.dart';
import '../navigation/navigation_screen.dart';
import '../places/place_search_screen.dart';
import '../places/place_sheet.dart';
import '../settings/settings_screen.dart';
import '../settings/visibility_screen.dart';
import '../settings/whats_new.dart';
import '../sharing/ghost_duration.dart';
import '../sharing/permission_flow.dart';
import '../status/status_sheet.dart';
import 'android_map_view.dart';
import 'cluster_sheet.dart';
import 'map_layers.dart';
import 'snowfall.dart';

class HomeMapScreen extends ConsumerStatefulWidget {
  const HomeMapScreen({super.key});

  @override
  ConsumerState<HomeMapScreen> createState() => HomeMapScreenState();
}

class HomeMapScreenState extends ConsumerState<HomeMapScreen> {
  MapLibreMapController? _controller;
  MapLayers? _layers;
  bool _centeredOnMe = false;
  Timer? _syncDebounce;
  Timer? _heightsDebounce;
  final _heightGrids = HeightGridStore(rootBundle);
  int _heightsSeq = 0;
  int _tallerCount = 0;

  /// Son GHSL güncellemesinde yükseltilen bina sayısı (testler için).
  @visibleForTesting
  int get debugTallerBuildings => _tallerCount;

  /// Entegrasyon testleri haritanın gerçekten çizildiğini buradan doğrular.
  @visibleForTesting
  MapLibreMapController? get debugController => _controller;

  @visibleForTesting
  MapLayers? get debugLayers => _layers;

  /// Entegrasyon testi için: haritaya uzun basmanın yaptığını yapar. iOS'ta
  /// test sürücüsünün dokunuşları yerel haritaya ulaşmıyor (UIKit'e gerçek
  /// dokunuş gerekir); orada akışın devamı bununla sınanır.
  @visibleForTesting
  Future<void> debugLongPress(math.Point<double> point, LatLng latLng) =>
      _onLongPress(point, latLng);

  @override
  void initState() {
    super.initState();
    // Ayarlardan konum izni verilip dönülünce paylaşım kendiliğinden başlasın
    // (D64). İzin penceresi açıkken de "resumed" gelir; akış o sırada
    // çalışıyorsa karışılmaz.
    _lifecycle = AppLifecycleListener(onResume: () {
      // Otomatik gece: arka planda geçen süre zamanlayıcıyı geciktirmiş olabilir (D87).
      if (ref.read(settingsProvider).autoNightMap) {
        ref.read(effectiveMapThemeProvider.notifier).recheck();
      }
      _refreshPermissionOnResume();
      _openAlertRoute();
      // iOS dokunuşu uygulama öne geldikten hemen sonra bildiriyor.
      Future.delayed(const Duration(seconds: 1), () {
        if (mounted) _openAlertRoute();
      });
    });
    WidgetsBinding.instance.addPostFrameCallback((_) {
      _startSharing();
      // Giriş yapılmadan açılmış bir davet bağlantısı bekliyor olabilir (D63).
      _openPendingInvite();
      // Uygulama bir bildirime dokunularak açıldıysa ilgili ekran (D149).
      _openAlertRoute();
      // Güncellemeden sonra bir kez "Yenilikler" (D155).
      if (shouldShowWhatsNew(ref.read(sharedPrefsProvider))) {
        unawaited(WhatsNewSheet.open(context, ref));
      }
    });
    // Arkadaşlardan gelen tepkiler (D109): uygulama kapalıyken gelenler de
    // açılınca bir kez gösterilir.
    ref.listenManual(unseenPokesProvider, (_, next) {
      if (next.isNotEmpty) _schedulePokeNotice();
    }, fireImmediately: true);
  }

  bool _pokeNoticeScheduled = false;

  /// Gösterim bir sonraki karede: listenManual derleme sırasında da
  /// çağrılabilir; o an SnackBar açılamaz.
  void _schedulePokeNotice() {
    if (_pokeNoticeScheduled) return;
    _pokeNoticeScheduled = true;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      _pokeNoticeScheduled = false;
      if (!mounted) return;
      final pokes = ref.read(unseenPokesProvider);
      if (pokes.isEmpty) return;
      final l = context.l10n;
      final text = pokes.length == 1
          ? l.pokeFromOne(pokes.single.emoji, pokes.single.name)
          : l.pokeFromMany([for (final p in pokes) '${p.emoji} ${p.name}'].join(' · '));
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(
        key: const Key('poke-snack'),
        content: Text(text),
      ));
      HapticFeedback.lightImpact();
      ref.read(pokesSeenProvider.notifier).markSeen(
            pokes.map((p) => p.at).reduce((a, b) => a.isAfter(b) ? a : b),
          );
    });
  }

  /// Dokunulan bildirimin ekranı (D149): istek → Arkadaşlar, davet →
  /// Buluşmalar, mesaj → o kişiyle sohbet. Yön bir kez alınır.
  Future<void> _openAlertRoute() async {
    final route = await ref.read(localAlertsProvider).takeRoute();
    if (route == null || !mounted) return;
    final nav = Navigator.of(context);
    if (route == 'friends') {
      openFriends();
    } else if (route == 'meetups') {
      nav.push(MaterialPageRoute<void>(builder: (_) => const MeetupsScreen()));
    } else if (route == 'ghost') {
      // Simgeye uzun basma kısayolu (D152): kapalıysa süre seçilir,
      // açıksa kapatılır.
      if (ref.read(settingsProvider).ghostMode) {
        ref.read(settingsProvider.notifier).setGhostMode(false);
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(
          key: const Key('ghost-off-snack'),
          content: Text(context.l10n.ghostOffNow),
        ));
      } else {
        unawaited(GhostDurationSheet.open(context));
      }
    } else if (route.startsWith('chat:')) {
      final peer = route.substring(5);
      if (ref.read(friendViewProvider(peer)) == null) return;
      nav.push(MaterialPageRoute<void>(builder: (_) => DirectChatScreen(peer: peer)));
    }
  }

  void _openPendingInvite() {
    if (!mounted) return;
    final code = ref.read(pendingInviteProvider.notifier).take();
    if (code != null) handleIncomingInvite(context, ref, code);
  }

  @override
  void dispose() {
    _syncDebounce?.cancel();
    _heightsDebounce?.cancel();
    _lifecycle?.dispose();
    _layers?.dispose();
    super.dispose();
  }

  AppLifecycleListener? _lifecycle;
  bool _permissionFlowRunning = false;

  Future<void> _startSharing() async {
    final l = context.l10n;
    final tracker = ref.read(locationTrackerProvider.notifier)
      ..notificationTitle = l.notifTitle
      ..notificationText = l.notifText;
    _permissionFlowRunning = true;
    try {
      await runPermissionFlow(context, ref);
      await tracker.start();
    } finally {
      _permissionFlowRunning = false;
    }
  }

  Future<void> _refreshPermissionOnResume() async {
    if (_permissionFlowRunning || !mounted) return;
    final before = ref.read(locationTrackerProvider);
    if (before.access == null || before.hasPermission) return;
    final notifier = ref.read(locationTrackerProvider.notifier);
    await notifier.refreshAccess();
    if (!mounted || _permissionFlowRunning) return;
    final now = ref.read(locationTrackerProvider);
    if (now.hasPermission && !now.tracking) await notifier.start();
  }

  /// Konum şeridine dokunulunca: izin hiç sorulmadıysa açıklamalı izin akışı;
  /// kalıcı retteyse uygulamanın, telefonun konumu kapalıysa telefonun konum
  /// ayarları doğrudan açılır (araya bildirim girmez, D64).
  Future<void> _fixLocation(LocationAccess access) async {
    final source = ref.read(locationSourceProvider);
    switch (access) {
      case LocationAccess.deniedForever:
        await source.openSettings();
      case LocationAccess.serviceDisabled:
        await source.openLocationSettings();
      default:
        await _startSharing();
    }
  }

  void _openInvite() => showModalBottomSheet<void>(
        context: context,
        sheetAnimationStyle: sheetMotion(context),
        isScrollControlled: true,
        builder: (_) => const InviteSheet(),
      );

  void _onMapCreated(MapLibreMapController c) {
    _controller = c;
    c.onFeatureTapped.add(_onFeatureTapped);
  }

  bool _animateMoves = true;

  Future<void> _onStyleLoaded() async {
    final c = _controller;
    if (c == null || !mounted) return;
    _layers?.dispose();
    final layers = _layers = MapLayers(c)
      ..animateMoves = _animateMoves
      ..flatBuildings = MapPalette.of(ref.read(effectiveMapThemeProvider)).flatBuildings;
    await layers.init();
    if (!mounted) return;
    // Kümeleme kameranın zoom'una göre (D123); sonra her kamera duruşunda.
    if (c.cameraPosition?.zoom case final z?) await layers.setZoom(z);
    if (!mounted) return;
    _tallerCount = 0;
    await _applyMode(ref.read(settingsProvider).mapMode, animate: false);
    if (!mounted) return;
    await _sync();
  }

  void _onCameraIdle() {
    if (_controller?.cameraPosition?.zoom case final z?) unawaited(_layers?.setZoom(z));
    if (_controller?.cameraPosition?.target case final t?) {
      ref.read(lastMapCenterProvider.notifier).set(toGeo(t));
    }
    _heightsDebounce?.cancel();
    _heightsDebounce = Timer(const Duration(milliseconds: 400), refreshBuildingHeights);
  }

  /// Yürüyüş (3B) modunda ekrandaki yüksekliği bilinmeyen binalara GHSL
  /// ızgarasından hücre ortalamasını verir (D54). Izgarası olmayan yerde ya da
  /// bir hata olursa hiçbir şey değişmez (12 m varsayılanı kalır).
  @visibleForTesting
  Future<void> refreshBuildingHeights() async {
    final layers = _layers;
    final c = _controller;
    if (layers == null || c == null || !layers.ready || !mounted) return;
    if (ref.read(settingsProvider).mapMode != MapMode.walking) return;
    final cam = c.cameraPosition;
    if (cam == null || cam.zoom < 15) return;
    final seq = ++_heightsSeq;
    final grid = await _heightGrids.gridFor(toGeo(cam.target));
    if (!mounted || seq != _heightsSeq) return;
    if (grid == null) {
      if (_tallerCount > 0) {
        _tallerCount = 0;
        await layers.setTallerBuildings(const []);
      }
      return;
    }
    // Harita koordinatları her platformda mantıksal nokta (maplibre_gl 0.28, D84).
    final size = MediaQuery.sizeOf(context);
    final features = await layers.unknownHeightBuildings(
      Rect.fromLTWH(0, 0, size.width, size.height),
    );
    if (!mounted || seq != _heightsSeq) return;
    final taller = await enrichBuildingsAsync(
      features,
      grid,
      defaultHeightM: MapStyleBuilder.unknownBuildingHeightM,
    );
    if (!mounted || seq != _heightsSeq) return;
    _tallerCount = taller.length;
    await layers.setTallerBuildings(taller);
  }

  /// Uygulama arka plandayken gelen değişiklikler haritaya gönderilmez
  /// (görünmeyen harita için yerel kanala avatar/GeoJSON taşımak boşuna
  /// işlemci, D60); ön plana dönünce tek seferde eşitlenir.
  bool _syncWhenVisible = false;

  /// Yarış modundaki buluşmalarımda yeni varanları bildirir (D67). Yeni
  /// görünen buluşmanın eski varışları bildirilmez.
  Future<void> _announceArrivals(
    AppLocalizations l,
    List<Meetup> previous,
    List<Meetup> next,
  ) async {
    final me = ref.read(currentUidProvider);
    final messenger = ScaffoldMessenger.of(context);
    final before = {for (final m in previous) m.id: m};
    var buzzed = false;
    for (final m in next) {
      final old = before[m.id];
      if (!m.race || old == null) continue;
      final standings = m.standings(DateTime.now());
      for (final s in standings) {
        if (s.kind != StandingKind.arrived || old.arrivedAt(s.uid) != null) continue;
        final String text;
        if (s.uid == me) {
          text = l.raceYouArrivedSnack(s.place!);
        } else {
          final name = await _nameOf(m, s.uid);
          if (!mounted) return;
          text = l.raceArrivedSnack(name, s.place!);
        }
        // Varış bildirimi hissedilsin (§4.7, D100); aynı anda birkaç kişi
        // varsa tek titreşim.
        if (!buzzed) {
          buzzed = true;
          unawaited(HapticFeedback.mediumImpact());
        }
        messenger.showSnackBar(SnackBar(
          key: const Key('race-snack'),
          content: Text(text),
        ));
      }
    }
  }

  /// Arkadaşım olmayan yarışçının adı da gösterilebilsin (profil okunabilir).
  Future<String> _nameOf(Meetup m, String uid) async {
    if (uid == m.ownerId && m.ownerName.isNotEmpty) return m.ownerName;
    final known = ref.read(friendViewProvider(uid))?.user?.displayName;
    if (known != null) return known;
    try {
      return (await ref.read(userRepoProvider).getUser(uid))?.displayName ?? '…';
    } catch (_) {
      return '…';
    }
  }

  void _scheduleSync() {
    if (!ref.read(appForegroundProvider)) {
      _syncWhenVisible = true;
      return;
    }
    _syncDebounce?.cancel();
    _syncDebounce = Timer(const Duration(milliseconds: 150), _sync);
  }

  /// Eşitlemeler üst üste binmez: biri sürerken gelenler tek bir ek turda
  /// (güncel veriyle) birleşir; kuyruk büyüyüp iğneler gecikmez (D46).
  /// Her harita katmanı nesnesinin (stil her yüklendiğinde yenisi) kendi
  /// sırası var: eski haritada yanıtı hiç gelmeyen bir çağrı (ör. uygulama
  /// arka plandan dönerken) yeni haritanın eşitlemesini kilitlemez.
  CoalescingRunner? _syncRunner;
  MapLayers? _syncRunnerFor;

  Future<void> _sync() {
    final layers = _layers;
    if (layers == null) return Future.value();
    if (!identical(_syncRunnerFor, layers)) {
      _syncRunnerFor = layers;
      _syncRunner = CoalescingRunner(() => _syncNow(layers));
    }
    return _syncRunner!.run();
  }

  Future<void> _syncNow(MapLayers layers) async {
    if (!identical(layers, _layers) || !layers.ready || !mounted) return;
    final now = DateTime.now();
    final sample = ref.read(locationTrackerProvider).me;
    final me = sample?.point;
    final myProfile = ref.read(myProfileProvider).value;
    final friends = ref.read(friendViewsProvider);
    // Seçili çember (D124): haritada yalnız onun üyeleri.
    final circle = ref.read(activeCircleProvider);
    // Temanın arkadaş halkası (Neon'da camgöbeği, D138); yoksa beyaz.
    final ringHex = MapPalette.of(ref.read(effectiveMapThemeProvider)).avatarRing;
    final baseRing = ringHex == null
        ? null
        : Color(0xFF000000 | int.parse(ringHex.substring(1), radix: 16));
    final markers = <PersonMarker>[
      for (final f in friends)
        if (f.user != null && f.location != null &&
            (circle == null || circle.members.contains(f.uid)))
          PersonMarker(
            user: f.user!,
            point: f.location!.point,
            stale: f.isStale(now),
            // Durum yoksa pil azalmışsa 🔋 (D116), sonra yer (🏠 💼 🎓,
            // D111), o da yoksa araçtaki arkadaşa 🚗 rozeti (D101).
            statusEmoji: f.status?.emoji ??
                (f.location!.lowBattery ? '🔋' : null) ??
                f.location!.place?.emoji ??
                motionBadge(f.location!, now),
            approx: f.location!.approximate,
            // Yürüyor ya da araçta: konumu güncellenince dibinde dalga (D132).
            moving: motionOf(f.location!, now) != null,
            baseRing: baseRing,
          ),
      if (me != null && myProfile != null)
        PersonMarker(
          user: myProfile,
          point: me,
          isMe: true,
          // Hayalet moddayken kendi avatarımda 👻 (yalnız bende görünür, D101).
          statusEmoji: ref.read(myStatusProvider)?.emoji ??
              (ref.read(settingsProvider).ghostMode ? '👻' : null),
          // Halka seçili vurgu renginde (D106).
          ring: ref.read(settingsProvider).accent.color,
          // Hareket ederken gidilen yön (D126); dururken GPS yönü anlamsız.
          heading: sample!.speedMps >= headingMinSpeedMps ? sample.heading : null,
        ),
    ];
    final meetups = [
      for (final m in ref.read(acceptedMeetupsProvider))
        MeetupMarker(
          id: m.id,
          // İleri saatliyse ne zaman başlayacağı da yazar (D153).
          title: m.upcoming(DateTime.now()) ? '${m.title} · ${startsText(context, m.startsAt!)}' : m.title,
          point: m.point,
        ),
    ];
    await layers.setPeople(markers);
    await layers.setMeetups(meetups);
    // Stil yeniden yüklenince (tema değişimi) arama iğneleri de geri gelsin.
    await layers.setPlaces(_placePins(_places));
  }

  Future<void> _applyMode(MapMode mode, {bool animate = true}) async {
    final c = _controller;
    if (c == null || !mounted) return;
    final me = ref.read(locationTrackerProvider).point;
    await _layers?.setBuildings3d(mode == MapMode.walking);
    if (!mounted) return;
    final pos = c.cameraPosition;
    final target = me != null ? toLatLng(me) : pos?.target;
    if (target == null) return;
    final update = CameraUpdate.newCameraPosition(CameraPosition(
      target: target,
      zoom: switch (mode) {
        MapMode.walking => 17.2,
        // Yürüyüşten (17,2) gelince eski Araç görünümüne (14,5) döner; aksi
        // halde kişinin seçtiği yakınlık korunur (en az 14). Yakın kalınca
        // 300 m ötedeki arkadaşlar ekran dışında kalıyordu (CI #36).
        MapMode.driving => drivingZoom(pos?.zoom),
      },
      tilt: mode == MapMode.walking ? 60 : 0,
      bearing: mode == MapMode.walking ? (pos?.bearing ?? 0) : 0,
    ));
    await moveCameraTo(
      c,
      update,
      animate: animate && _animateMoves,
      duration: const Duration(milliseconds: 900),
    );
  }

  Future<void> _recenter() async {
    final me = ref.read(locationTrackerProvider).point;
    if (me == null) {
      await _startSharing();
      return;
    }
    await moveCameraTo(
      _controller,
      CameraUpdate.newLatLng(toLatLng(me)),
      animate: _animateMoves,
    );
  }

  void _onFeatureTapped(
    math.Point<double> point,
    LatLng latLng,
    String id,
    String layerId,
    Annotation? annotation,
  ) {
    if (layerId == MapLayers.peopleLayer) {
      _openPersonPin(id);
    } else if (layerId == MapLayers.meetupLayer) {
      _openMeetup(id);
    } else if (layerId == MapLayers.placesLayer) {
      if (int.tryParse(id) case final i?) _openPlacePin(i);
    }
  }

  Future<void> _onMapClick(math.Point<double> point, LatLng latLng) async {
    final hit = await _layers?.hitTest(point);
    if (hit == null || !mounted) return;
    if (hit.uid != null) _openPersonPin(hit.uid!);
    if (hit.meetupId != null) _openMeetup(hit.meetupId!);
    if (hit.placeIndex != null) _openPlacePin(hit.placeIndex!);
  }

  static List<({GeoPoint point, String title, String emoji})> _placePins(List<Place> places) =>
      [for (final p in places) (point: p.point, title: p.name, emoji: p.emoji)];

  /// "Haritada göster" ile haritadaki arama sonuçları (D121).
  List<Place> _places = const [];
  PlaceCategory? _placesCategory;

  DateTime _lastPlacePinOpen = DateTime(2000);

  void _openPlacePin(int i) {
    // onFeatureTapped ve onMapClick aynı dokunuşta ikisi birden gelebilir.
    final now = DateTime.now();
    if (_sheetOpen || i < 0 || i >= _places.length ||
        now.difference(_lastPlacePinOpen) < const Duration(milliseconds: 800)) {
      return;
    }
    _lastPlacePinOpen = now;
    unawaited(showPlace(_places[i]));
  }

  /// Arama sonuçlarının hepsini küçük iğnelerle gösterir, kamerayı hepsini
  /// içine alacak şekilde ayarlar (D121).
  @visibleForTesting
  Future<void> showPlaces(PlaceResults results) async {
    final places = results.places;
    setState(() {
      _places = places;
      _placesCategory = results.category;
    });
    await _layers?.setPlaces(_placePins(places));
    if (!mounted || places.isEmpty) return;
    var south = places.first.point.lat, north = south;
    var west = places.first.point.lng, east = west;
    for (final p in places) {
      south = math.min(south, p.point.lat);
      north = math.max(north, p.point.lat);
      west = math.min(west, p.point.lng);
      east = math.max(east, p.point.lng);
    }
    // Hepsi aynı noktadaysa sınır kutusu sıfır olur: yakınlaşarak göster.
    final update = haversineMeters(GeoPoint(south, west), GeoPoint(north, east)) < 50
        ? CameraUpdate.newLatLngZoom(toLatLng(places.first.point), 16)
        : CameraUpdate.newLatLngBounds(
            LatLngBounds(southwest: LatLng(south, west), northeast: LatLng(north, east)),
            left: 48,
            top: 180,
            right: 48,
            bottom: 160,
          );
    unawaited(moveCameraTo(
      _controller,
      update,
      animate: _animateMoves,
      duration: const Duration(milliseconds: 800),
    ));
  }

  void _clearPlaces() {
    setState(() {
      _places = const [];
      _placesCategory = null;
    });
    unawaited(_layers?.setPlaces(const []));
  }

  bool _sheetOpen = false;

  /// Bu hızın altında (≈ yavaş yürüyüş) yön oku gösterilmez (D126).
  static const headingMinSpeedMps = 0.7;

  DateTime _lastClusterOpen = DateTime(2000);

  /// Haritadaki bir avatara dokununca: kümeyse (D123) kümeyi aç, değilse
  /// kişinin kartını.
  void _openPersonPin(String uid) {
    _layers?.bounce(uid);
    final members = _layers?.clusterAt(uid);
    if (members == null || members.length < 2) {
      _openPerson(uid);
      return;
    }
    // onFeatureTapped ve onMapClick aynı dokunuşta ikisi birden gelebilir:
    // kamera iki kez yaklaşmasın.
    final now = DateTime.now();
    if (now.difference(_lastClusterOpen) < const Duration(milliseconds: 800)) return;
    _lastClusterOpen = now;
    unawaited(openCluster(members));
  }

  /// Kümeye dokunuş (D123): kamera üyeleri ayıracak kadar yaklaşır; en yakın
  /// düzeyde de ayrılmıyorlarsa (aynı yerdeler) liste açılır, seçilenin kartı
  /// gelir.
  @visibleForTesting
  Future<void> openCluster(List<({String uid, GeoPoint point})> members) async {
    if (_sheetOpen || !mounted) return;
    final points = [for (final m in members) m.point];
    final zoom = _controller?.cameraPosition?.zoom;
    final target = zoom == null
        ? null
        : AvatarClusters.expansionZoom(
            points,
            zoom,
            fitDp: MediaQuery.sizeOf(context).shortestSide * 0.6,
          );
    if (target != null) {
      await moveCameraTo(
        _controller,
        CameraUpdate.newLatLngZoom(toLatLng(AvatarClusters.center(points)), target),
        animate: _animateMoves,
      );
      return;
    }
    _sheetOpen = true;
    final uid = await showModalBottomSheet<String>(
      context: context,
      sheetAnimationStyle: sheetMotion(context),
      isScrollControlled: true,
      builder: (_) => ClusterSheet(uids: [for (final m in members) m.uid]),
    ).whenComplete(() => _sheetOpen = false);
    if (uid != null && mounted) _openPerson(uid);
  }

  void _openPerson(String uid) {
    if (_sheetOpen) return;
    if (uid == ref.read(currentUidProvider)) {
      openStatus();
      return;
    }
    _sheetOpen = true;
    showModalBottomSheet<void>(
      context: context,
      sheetAnimationStyle: sheetMotion(context),
      builder: (_) => FriendSheet(uid: uid),
    ).whenComplete(() => _sheetOpen = false);
  }

  /// Kendi avatarıma ya da "Durumun" düğmesine dokununca (D53).
  @visibleForTesting
  Future<void> openStatus() async {
    if (_sheetOpen) return;
    _sheetOpen = true;
    await showModalBottomSheet<void>(
      context: context,
      sheetAnimationStyle: sheetMotion(context),
      isScrollControlled: true,
      builder: (_) => const StatusSheet(),
    ).whenComplete(() => _sheetOpen = false);
  }

  void openFriends() => Navigator.of(context).push(
        MaterialPageRoute<void>(builder: (_) => const FriendsScreen()),
      );

  DateTime _lastMeetupOpen = DateTime(2000);

  void _openMeetup(String id) {
    // onFeatureTapped ve onMapClick aynı dokunuşta ikisi birden gelebilir.
    final now = DateTime.now();
    if (now.difference(_lastMeetupOpen) < const Duration(milliseconds: 800)) {
      return;
    }
    _lastMeetupOpen = now;
    Navigator.of(context).push(MaterialPageRoute<void>(
      builder: (_) => MeetupDetailScreen(meetupId: id),
    ));
  }

  /// Yer arama → seçilen yeri haritada göster → yer kartı → işlem (D51).
  Future<void> openPlaceSearch() async {
    if (_sheetOpen) return;
    final target = _controller?.cameraPosition?.target;
    final mapCenter = target == null ? null : toGeo(target);
    final near = ref.read(locationTrackerProvider).point ?? mapCenter;
    // Haritanın gösterdiği bölge: başka bir semtte buluşma ararken o
    // bölgedeki kafeler/parklar listelensin (D56). Alınamazsa yalnız merkez.
    GeoBounds? mapArea;
    try {
      final r = await _controller
          ?.getVisibleRegion()
          .timeout(const Duration(milliseconds: 800));
      if (r != null) {
        final visible = GeoBounds(
          r.southwest.latitude,
          r.southwest.longitude,
          r.northeast.latitude,
          r.northeast.longitude,
        );
        mapArea = mapCenter == null ? visible : visible.focusedOn(mapCenter);
      }
    } catch (_) {}
    if (!mounted) return;
    final result = await Navigator.of(context).push<Object>(
      MaterialPageRoute(
        builder: (_) => PlaceSearchScreen(
          near: near,
          mapCenter: mapCenter,
          mapArea: mapArea,
        ),
      ),
    );
    if (result == null || !mounted) return;
    // Yeni arama eskisinin iğnelerinin yerini alır.
    if (_places.isNotEmpty) _clearPlaces();
    switch (result) {
      case PlaceResults():
        await showPlaces(result);
      case Place():
        await showPlace(result);
    }
  }

  /// Yeri iğneyle gösterir ve kartını açar.
  @visibleForTesting
  Future<void> showPlace(Place place) async {
    await _layers?.setPlace(place.point, title: place.name, emoji: place.emoji);
    if (!mounted) return;
    unawaited(moveCameraTo(
      _controller,
      CameraUpdate.newLatLngZoom(toLatLng(place.point), 16),
      animate: _animateMoves,
      duration: const Duration(milliseconds: 800),
    ));
    _sheetOpen = true;
    final action = await showModalBottomSheet<PlaceAction>(
      context: context,
      sheetAnimationStyle: sheetMotion(context),
      builder: (_) => PlaceSheet(place: place),
    ).whenComplete(() => _sheetOpen = false);
    if (!mounted) return;
    switch (action) {
      case PlaceAction.directions:
        await Navigator.of(context).push(MaterialPageRoute<void>(
          builder: (_) => NavigationScreen.place(place: place),
        ));
      case PlaceAction.meetup:
        _sheetOpen = true;
        await showModalBottomSheet<void>(
          context: context,
          sheetAnimationStyle: sheetMotion(context),
          isScrollControlled: true,
          builder: (_) => CreateMeetupSheet(
            point: place.point,
            initialTitle: place.name,
          ),
        ).whenComplete(() => _sheetOpen = false);
      case PlaceAction.googleMaps:
        final ok = await ExternalMaps.open(ExternalMaps.place(place.point));
        if (!ok && mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(content: Text(context.l10n.couldNotOpenMaps)),
          );
        }
      case null:
        break;
    }
    await _layers?.setPlace(null);
  }

  Future<void> _onLongPress(math.Point<double> point, LatLng latLng) async {
    // Bir arkadaşın avatarına ya da buluşma iğnesine uzun basmak onu açar
    // (yavaş bir telefonda kısa dokunuş da uzun basmaya dönebilir); boş bir
    // yere uzun basmak orada buluşma noktası oluşturur.
    final hit = await _layers?.hitTest(point);
    if (!mounted) return;
    final uid = hit?.uid;
    if (uid != null && uid != ref.read(currentUidProvider)) {
      _openPersonPin(uid);
      return;
    }
    final meetupId = hit?.meetupId;
    if (meetupId != null) {
      _openMeetup(meetupId);
      return;
    }
    if (_sheetOpen) return;
    _sheetOpen = true;
    // Dokunsal geri bildirim: uzun basma "tuttu" (§4.7, D90).
    unawaited(HapticFeedback.mediumImpact());
    await showModalBottomSheet<void>(
      context: context,
      sheetAnimationStyle: sheetMotion(context),
      isScrollControlled: true,
      builder: (_) => CreateMeetupSheet(point: toGeo(latLng)),
    ).whenComplete(() => _sheetOpen = false);
  }

  @override
  Widget build(BuildContext context) {
    final l = context.l10n;
    // Avatarlar yeni konuma, kamera yeni yere kayarak gider; "animasyonları
    // kaldır" açıksa doğrudan (D107, D108).
    _animateMoves = !MediaQuery.disableAnimationsOf(context);
    _layers?.animateMoves = _animateMoves;
    final settings = ref.watch(settingsProvider);
    final style = ref.watch(mapStyleProvider);
    // Arkadaşlar rozeti: gelen istekler + okunmamış mesajı olan arkadaşlar (D130).
    final int requests = (ref.watch(incomingRequestsProvider).value?.length ?? 0) +
        ref.watch(directUnreadCountProvider);
    final invites = ref.watch(pendingInvitesCountProvider);
    final myStatus = ref.watch(myStatusProvider);
    final activeCircle = ref.watch(activeCircleProvider);
    // Durumuma "Geliyorum 👋" (D65) ya da "Ben de" (D118) diyen arkadaşlar:
    // şeritte adları, yenisi gelince kısa bildirim (uygulama açıkken; anlık
    // bildirim yok).
    final coming = ref.watch(replyingFriendsProvider);
    ref.listen(replyingFriendsProvider, (previous, next) {
      final seen = {for (final c in previous?.items ?? const []) c.uid};
      final fresh = [for (final c in next.items) if (!seen.contains(c.uid)) c.name];
      final mine = ref.read(myStatusProvider);
      if (fresh.isEmpty || mine == null) return;
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(
        key: const Key('coming-snack'),
        content: Text(replyLine(l, mine, fresh)),
      ));
    });
    // Varış kaydı ve yarış modunda yoldayken ETA yayını (D67); yarışta biri
    // varınca kısa bildirim.
    ref.watch(meetupReporterProvider);
    // Arka planda istek/davet/mesaj/dürt bildirimi (D149).
    ref.watch(eventAlertsProvider);
    ref.listen(acceptedMeetupsProvider, (previous, next) {
      if (previous != null) _announceArrivals(l, previous, next);
    });
    // Boş ve hata durumları (D64).
    final access = ref.watch(locationTrackerProvider.select((s) => s.access));
    final locationOff = access == LocationAccess.denied ||
        access == LocationAccess.deniedForever ||
        access == LocationAccess.serviceDisabled;
    final offline = ref.watch(onlineProvider).value == false;
    final noFriends = ref.watch(friendsProvider.select((a) => a.hasValue && a.value!.isEmpty)) &&
        (ref.watch(outgoingRequestsProvider).value?.isEmpty ?? false);

    // Veri değiştikçe haritayı güncelle.
    ref.listen(friendViewsProvider, (_, _) => _scheduleSync());
    ref.listen(acceptedMeetupsProvider, (_, _) => _scheduleSync());
    ref.listen(myProfileProvider, (_, _) => _scheduleSync());
    ref.listen(myStatusProvider, (_, _) => _scheduleSync());
    ref.listen(activeCircleProvider, (_, _) => _scheduleSync());
    // Kendi avatarım: 👻 rozeti ve vurgu rengindeki halka (D101, D106).
    ref.listen(settingsProvider.select((s) => (s.ghostMode, s.accent)), (_, _) => _scheduleSync());
    ref.listen(pendingInviteProvider, (_, code) {
      if (code != null) _openPendingInvite();
    });
    ref.listen(appForegroundProvider, (_, visible) {
      if (visible && _syncWhenVisible) {
        _syncWhenVisible = false;
        _scheduleSync();
      }
    });
    ref.listen(locationTrackerProvider.select((s) => s.point), (prev, next) {
      _scheduleSync();
      if (!_centeredOnMe && next != null && _controller != null) {
        _centeredOnMe = true;
        _applyMode(ref.read(settingsProvider).mapMode);
      }
    });
    // Yön oku (D126): konum aynı kalsa da durunca kalksın, dönünce dönsün.
    ref.listen(
      locationTrackerProvider.select((s) {
        final m = s.me;
        return m != null && m.speedMps >= headingMinSpeedMps ? m.heading.round() : null;
      }),
      (_, _) => _scheduleSync(),
    );
    ref.listen(settingsProvider.select((s) => s.mapMode), (_, m) => _applyMode(m));

    final seedCenter = ref.read(backendProvider).seed?.center ??
        const GeoPoint(41.0082, 28.9784);

    // Denetimler haritanın koyuluğunu izler: Gece temasında koyu (D77, D88).
    return MapChromeTheme(
      dark: MapPalette.of(ref.watch(effectiveMapThemeProvider)).dark,
      child: Scaffold(
      // Klavye açılınca (ör. buluşma adı yazılırken) harita küçülmesin: yerel
      // harita görünümünü her klavye açılıp kapanışında yeniden boyutlamak hem
      // pahalı hem de bazı GPU sürücülerinde haritanın bir kısmını boş
      // bırakıyor. Alttaki formlar klavye boşluğunu kendileri bırakır.
      resizeToAvoidBottomInset: false,
      body: Stack(
        children: [
          MapLibreMap(
            // Android: Hybrid Composition (D36, D84).
            androidView: androidMapView(),
            styleString: style,
            initialCameraPosition: CameraPosition(
              target: toLatLng(seedCenter),
              zoom: 14.5,
            ),
            onMapCreated: _onMapCreated,
            onStyleLoadedCallback: _onStyleLoaded,
            onCameraIdle: _onCameraIdle,
            onMapClick: _onMapClick,
            onMapLongClick: _onLongPress,
            trackCameraPosition: true,
            compassEnabled: true,
            tiltGesturesEnabled: true,
            rotateGesturesEnabled: true,
            attributionButtonPosition: AttributionButtonPosition.bottomLeft,
          ),
          // Kış temasında isteğe bağlı kar (D139): haritanın üstünde,
          // denetimlerin altında; dokunuşları geçirir.
          const Positioned.fill(child: SnowfallOverlay()),
          // Harita üstü kontrollerde yazı büyütmesi 1,3 katla sınırlı: %200'de
          // alt çubuk ekrandan 250 px taşıyor, haritanın yarısı kapanıyordu.
          // Ekran okuyucu etiketlerin tamamını yine okur (D57).
          MediaQuery.withClampedTextScaling(
            maxScaleFactor: mapChromeMaxTextScale,
            child: SafeArea(
              child: Padding(
                padding: const EdgeInsets.all(12),
                child: Column(
                  children: [
                    Row(
                      children: [
                        Expanded(child: _SearchBar(onTap: openPlaceSearch)),
                        const SizedBox(width: 8),
                        _MyStatusButton(status: myStatus, onTap: openStatus),
                      ],
                    ),
                    const SizedBox(height: 8),
                    Row(
                      children: [
                        Expanded(child: _ModeSelector(mode: settings.mapMode)),
                        const SizedBox(width: 8),
                        _GhostButton(on: settings.ghostMode),
                      ],
                    ),
                    // Şeritler kendi alanında kayar: yatay ekranda (araç
                    // tutucusu) hepsi birden sığmıyordu (D70). Alan
                    // içeriği kadar yer kaplar; boşluk haritaya dokunmayı
                    // engellemez, alt düğmeler hep altta kalır.
                    Expanded(
                      child: Align(
                        alignment: Alignment.topCenter,
                        child: SingleChildScrollView(
                          child: Column(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              // Konumunu kim görüyor: yeni izleyici ya da
                              // dönemsel hatırlatma; en üstte (D71).
                              const ViewerNoticePill(),
                              // Ekran okuyucu açıkken haritadan listeye tek
                              // dokunuş (D92): harita bir platform görünümü,
                              // avatarlar okunmuyor.
                              if (MediaQuery.accessibleNavigationOf(context))
                                _NearestFriendPill(onTap: openFriends),
                              // Süreliyse bitiş saati; dokununca süre
                              // seçimi (D134).
                              if (settings.ghostMode)
                                _ActionPill(
                                  key: const Key('ghost-pill'),
                                  color: const Color(0xFFEDE7F6),
                                  text: [
                                    '👻 ${l.ghostModeOn}',
                                    if (settings.ghostUntil case final until?)
                                      l.ghostUntil(clockText(context, until)),
                                  ].join(' · '),
                                  icon: Icons.timer_outlined,
                                  onTap: () => GhostDurationSheet.open(context),
                                ),
                              if (myStatus != null)
                                Padding(
                                  padding: const EdgeInsets.only(top: 8),
                                  child: GestureDetector(
                                    key: const Key('my-status-pill'),
                                    onTap: openStatus,
                                    child: _Pill(
                                      color: const Color(0xFFFFF0F4),
                                      child: Column(
                                        mainAxisSize: MainAxisSize.min,
                                        crossAxisAlignment: CrossAxisAlignment.start,
                                        children: [
                                          StatusLine(status: myStatus),
                                          if (!coming.isEmpty)
                                            Text(
                                              key: const Key('coming-line'),
                                              replyLine(l, myStatus, coming.names),
                                              style: const TextStyle(fontWeight: FontWeight.w600),
                                            ),
                                        ],
                                      ),
                                    ),
                                  ),
                                ),
                              // Seçili çember (D124); dokununca herkes görünür.
                              if (activeCircle != null)
                                _ActionPill(
                                  key: const Key('pill-circle'),
                                  color: const Color(0xFFE8F5E9),
                                  text: '${activeCircle.emoji} '
                                      '${l.circleOnMapPill(activeCircle.name)}',
                                  icon: Icons.close_rounded,
                                  onTap: () =>
                                      ref.read(activeCircleIdProvider.notifier).select(null),
                                ),
                              // Haritadaki arama sonuçları; dokununca temizlenir (D121).
                              if (_places.isNotEmpty)
                                _ActionPill(
                                  key: const Key('pill-places'),
                                  color: const Color(0xFFF3E8FF),
                                  text: '${_placesCategory?.emoji ?? '📍'} '
                                      '${l.placesOnMapPill(_places.length)}',
                                  icon: Icons.close_rounded,
                                  onTap: _clearPlaces,
                                ),
                              if (locationOff)
                                _ActionPill(
                                  key: const Key('pill-location-off'),
                                  color: const Color(0xFFFFF3E0),
                                  text: '📍 ${access == LocationAccess.serviceDisabled ? l.locationServiceOffPill : l.locationOffPill}',
                                  onTap: () => _fixLocation(access!),
                                ),
                              if (offline)
                                Padding(
                                  padding: const EdgeInsets.only(top: 8),
                                  child: _Pill(
                                    key: const Key('pill-offline'),
                                    color: const Color(0xFFE3F2FD),
                                    child: Text('☁️ ${l.offlinePill}'),
                                  ),
                                ),
                              if (noFriends)
                                _ActionPill(
                                  key: const Key('pill-no-friends'),
                                  color: const Color(0xFFE8F5E9),
                                  text: '👋 ${l.noFriendsPill}',
                                  onTap: _openInvite,
                                ),
                            ],
                          ),
                        ),
                      ),
                    ),
                    // Düğmeler esnek: dar ekranda ya da büyük yazıda her biri payına
                    // düşen genişliğe kadar daralır, etiket "…" ile kısalır (D57).
                    Row(
                      crossAxisAlignment: CrossAxisAlignment.end,
                      children: [
                        Expanded(
                          child: Row(
                            crossAxisAlignment: CrossAxisAlignment.end,
                            children: [
                              Flexible(
                                child: _RoundButton(
                                  icon: Icons.people_alt_rounded,
                                  label: l.friends,
                                  badge: requests,
                                  onTap: openFriends,
                                ),
                              ),
                              const SizedBox(width: 10),
                              Flexible(
                                child: _RoundButton(
                                  icon: Icons.place_rounded,
                                  label: l.meetups,
                                  badge: invites,
                                  onTap: () => Navigator.of(context).push(
                                    MaterialPageRoute<void>(builder: (_) => const MeetupsScreen()),
                                  ),
                                ),
                              ),
                              const SizedBox(width: 10),
                              Flexible(
                                child: _RoundButton(
                                  icon: Icons.settings_rounded,
                                  label: l.settings,
                                  onTap: () => Navigator.of(context).push(
                                    MaterialPageRoute<void>(builder: (_) => const SettingsScreen()),
                                  ),
                                ),
                              ),
                            ],
                          ),
                        ),
                        const SizedBox(width: 8),
                        // Renk MapChromeTheme'in içinden okunsun (D88).
                        Builder(
                          builder: (context) => FloatingActionButton(
                            heroTag: 'recenter',
                            tooltip: l.myLocation,
                            backgroundColor: mapChromeSurface(context),
                            onPressed: _recenter,
                            child: const Icon(Icons.my_location_rounded),
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            ),
          ),
        ],
      ),
      ),
    );
  }
}

/// Harita üstü kontrollerin (arama, mod, alt çubuk) en büyük yazı ölçeği (D57).
const mapChromeMaxTextScale = 1.3;

/// Araç (2B) modunun yakınlığı: yürüyüşün yakın görünümünden gelince 14,5.
@visibleForTesting
double drivingZoom(double? current) {
  final z = current ?? 14.5;
  return z > 15.5 ? 14.5 : math.max(z, 14);
}

class _ModeSelector extends ConsumerWidget {
  const _ModeSelector({required this.mode});

  final MapMode mode;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l = context.l10n;
    return Material(
      color: mapChromeSurface(context),
      shape: const StadiumBorder(),
      elevation: 2,
      // Standart yoğunluk: dilimler 40 dp görünür, dokunma alanı 48 dp (D64;
      // eski "compact" ayarı alanı 40 dp'ye indiriyordu). Toplam yükseklik
      // değişmedi: eski 4 dp iç boşluğun yerini dokunma payı alıyor.
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 4),
        child: SegmentedButton<MapMode>(
          showSelectedIcon: false,
          segments: [
            ButtonSegment(
              value: MapMode.walking,
              icon: const Icon(Icons.directions_walk),
              label: Text(l.mapModeWalking),
            ),
            ButtonSegment(
              value: MapMode.driving,
              icon: const Icon(Icons.directions_car),
              label: Text(l.mapModeDriving),
            ),
          ],
          selected: {mode},
          onSelectionChanged: (s) =>
              ref.read(settingsProvider.notifier).setMapMode(s.first),
        ),
      ),
    );
  }
}

class _GhostButton extends ConsumerWidget {
  const _GhostButton({required this.on});

  final bool on;

  @override
  Widget build(BuildContext context, WidgetRef ref) => Tooltip(
        message: context.l10n.ghostMode,
        child: Material(
          color: on ? const Color(0xFFCDB4DB) : mapChromeSurface(context),
          shape: const CircleBorder(),
          elevation: 2,
          child: InkWell(
            key: const Key('ghost-toggle'),
            customBorder: const CircleBorder(),
            onTap: () {
              unawaited(HapticFeedback.selectionClick());
              ref.read(settingsProvider.notifier).setGhostMode(!on);
            },
            child: ConstrainedBox(
              constraints: const BoxConstraints(minWidth: 48, minHeight: 48),
              child: Padding(
                padding: const EdgeInsets.all(12),
                child: Center(
                  widthFactor: 1,
                  heightFactor: 1,
                  child: Text(on ? '👻' : '🙂', style: const TextStyle(fontSize: 22)),
                ),
              ),
            ),
          ),
        ),
      );
}

class _RoundButton extends StatelessWidget {
  const _RoundButton({
    required this.icon,
    required this.label,
    required this.onTap,
    this.badge = 0,
  });

  final IconData icon;
  final String label;
  final VoidCallback onTap;
  final int badge;

  @override
  Widget build(BuildContext context) {
    // Etiket de düğmenin parçası: insanlar yazıya da dokunuyor (önceden sadece
    // yuvarlak simge çalışıyordu, "Arkadaşlar" yazısına dokunmak bir şey yapmıyordu).
    return Semantics(
      button: true,
      label: badge > 0 ? '$label ($badge)' : label,
      // excludeSemantics alttaki dokunma eylemini de dışlar: ekran okuyucuda
      // çift dokunma bu eylemle çalışır (D106).
      onTap: onTap,
      excludeSemantics: true,
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: onTap,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Badge(
              isLabelVisible: badge > 0,
              label: Text('$badge'),
              child: Material(
                color: mapChromeSurface(context),
                shape: const CircleBorder(),
                elevation: 2,
                child: InkWell(
                  customBorder: const CircleBorder(),
                  onTap: onTap,
                  child: Padding(
                    padding: const EdgeInsets.all(14),
                    child: Icon(icon, color: mapChromeInk(context)),
                  ),
                ),
              ),
            ),
            const SizedBox(height: 4),
            _Pill(
              color: mapChromeSurface(context).withValues(alpha: 0.85),
              pastel: false,
              // Uzun çevirilerde de satır taşmasın (D57).
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 84),
                child: Text(
                  label,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(fontSize: 11),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// Arama çubuğunun sağında kendi avatarım (Google Maps'teki profil simgesi
/// gibi): dokununca "Şu an ne yapıyorsun?" kartı açılır. Durum varsa emojisi
/// sağ üstte rozet olarak görünür, yoksa küçük bir 💬 (D53).
class _MyStatusButton extends ConsumerWidget {
  const _MyStatusButton({required this.status, required this.onTap});

  final UserStatus? status;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final me = ref.watch(myProfileProvider).value;
    return Tooltip(
      message: context.l10n.setStatus,
      child: Material(
        color: mapChromeSurface(context),
        shape: const CircleBorder(),
        elevation: 2,
        child: InkWell(
          key: const Key('status-button'),
          customBorder: const CircleBorder(),
          onTap: onTap,
          child: Padding(
            padding: const EdgeInsets.all(4),
            child: Stack(
              clipBehavior: Clip.none,
              children: [
                UserAvatar(user: me, radius: 20),
                Positioned(
                  right: -6,
                  top: -6,
                  child: Container(
                    width: 22,
                    height: 22,
                    alignment: Alignment.center,
                    decoration: BoxDecoration(
                      color: mapChromeSurface(context),
                      shape: BoxShape.circle,
                      boxShadow: const [BoxShadow(color: Color(0x22000000), blurRadius: 2)],
                    ),
                    child: Text(
                      status?.emoji ?? '💬',
                      style: const TextStyle(fontSize: 12),
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _SearchBar extends ConsumerWidget {
  const _SearchBar({required this.onTap});

  final VoidCallback onTap;

  @override
  Widget build(BuildContext context, WidgetRef ref) => Material(
        color: mapChromeSurface(context),
        elevation: 2,
        shape: const StadiumBorder(),
        child: InkWell(
          key: const Key('map-search'),
          customBorder: const StadiumBorder(),
          onTap: onTap,
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
            child: Row(
              children: [
                Icon(Icons.search_rounded, color: mapChromeInk(context)),
                const SizedBox(width: 10),
                Expanded(
                  child: Text(
                    // Örnek marka yerine en sık gidilen yer (D148).
                    switch (ref.watch(topPlaceProvider)) {
                      final top? => context.l10n.searchFrequentHint(top),
                      null => context.l10n.searchPlacesHint,
                    },
                    // %75: beyaz üstünde 4,8:1 kontrast (WCAG AA, D64);
                    // gece kartında da 4,5:1'in üstünde (D88).
                    style: TextStyle(color: mapChromeInk(context).withValues(alpha: 0.75)),
                    overflow: TextOverflow.ellipsis,
                  ),
                ),
              ],
            ),
          ),
        ),
      );
}

/// Dokunulabilen bilgi şeridi: en az 48 dp yüksek (dokunma hedefi, D57).
/// Ekran okuyucu açıkken harita üstünde: en yakın arkadaş ve listeye tek
/// dokunuş (D92). Görenler için "Arkadaşlar" düğmesi zaten var; ekran okuyucu
/// ise haritadaki avatarları okuyamıyor.
class _NearestFriendPill extends ConsumerWidget {
  const _NearestFriendPill({required this.onTap});

  final VoidCallback onTap;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l = context.l10n;
    final me = ref.watch(locationTrackerProvider.select((s) => s.point));
    final friends = ref.watch(friendViewsProvider);
    if (friends.isEmpty) return const SizedBox.shrink();
    final nearest = sortByDistance(friends, me).first;
    final at = nearest.location?.point;
    final text = me != null && at != null
        ? l.nearestFriendPill(
            nearest.user?.displayName ?? '…',
            l.distanceDirection(
              formatDistance(haversineMeters(me, at), locale: context.lang),
              l.compassDir(compassPoint(bearingDegrees(me, at))),
            ),
          )
        : l.friendsListPill;
    return _ActionPill(
      key: const Key('pill-nearby-list'),
      color: const Color(0xFFF3E5F5),
      text: '📋 $text',
      onTap: onTap,
    );
  }
}

class _ActionPill extends StatelessWidget {
  const _ActionPill({
    super.key,
    required this.text,
    required this.color,
    required this.onTap,
    this.icon = Icons.chevron_right_rounded,
  });

  final String text;
  final Color color;
  final VoidCallback onTap;
  final IconData icon;

  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.only(top: 8),
        child: Material(
          color: color,
          shape: const StadiumBorder(),
          clipBehavior: Clip.antiAlias,
          child: InkWell(
            onTap: onTap,
            child: ConstrainedBox(
              constraints: const BoxConstraints(minHeight: 48),
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 6),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  // Pastel şerit: iki temada da koyu mürekkep (D77, D88).
                  children: [
                    Flexible(child: Text(text, style: const TextStyle(color: AppColors.ink))),
                    const SizedBox(width: 4),
                    Icon(icon, size: 18, color: AppColors.ink),
                  ],
                ),
              ),
            ),
          ),
        ),
      );
}

class _Pill extends StatelessWidget {
  const _Pill({super.key, required this.child, required this.color, this.pastel = true});

  final Widget child;
  final Color color;

  /// Pastel şerit: yazı iki temada da koyu mürekkep (D77, D88). Denetim
  /// zemininde (yarı saydam kart) temanın yazı rengi.
  final bool pastel;

  @override
  Widget build(BuildContext context) => Container(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
        decoration: BoxDecoration(
          color: color,
          borderRadius: BorderRadius.circular(99),
        ),
        child: pastel
            ? IconTheme.merge(
                data: const IconThemeData(color: AppColors.ink),
                child: DefaultTextStyle.merge(
                  style: const TextStyle(color: AppColors.ink),
                  child: child,
                ),
              )
            : child,
      );
}
