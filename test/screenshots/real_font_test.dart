// Gerçek yazı tipiyle ekran görüntüleri (GELISTIRME_PLANI §13.1 6. sıra, D66).
//
// Diğer widget testleri Flutter'ın test yazı tipini kullanır: her harf tam kare
// çizilir, emoji çizilmez. Taşmayı yakalamak için iyi, ama ekranın gerçekte nasıl
// göründüğünü göstermez. Burada uygulamanın yazı tipi Nunito (D103), Flutter
// SDK'nın içindeki Roboto ve Noto Color Emoji yüklenir; ana ekranlar telefon boyutunda
// (1080×2400 px, 411×914 dp) Türkçe ve İngilizce çizilir:
// - Hata ya da taşma olmamalı.
// - Normal yazı boyutunda hiçbir metin "…" ile kesilmemeli (gerçek harf
//   genişlikleriyle). Bilerek kısaltılan satırlar aşağıda gerekçesiyle.
// - Görüntüler `build/screenshots/<dil>/` altına PNG olarak yazılır: emülatör
//   olmadan görsel kontrol ve mağaza görselleri için taslak.
//
// Harita bir platform görünümü olduğu için testte çizilmez; yerinde düz bir zemin
// var. Haritalı görüntüler CI'daki emülatör testinden gelir.
import 'dart:io';
import 'dart:ui' as ui;

import 'package:arkada/core/places/place.dart';
import 'package:arkada/app.dart' show buildTheme;
import 'package:arkada/core/geo/geo.dart';
import 'package:arkada/core/location/day_history.dart';
import 'package:arkada/core/location/location_source.dart';
import 'package:arkada/core/location/upload_policy.dart';
import 'package:arkada/core/device/battery_optimization.dart';
import 'package:arkada/data/models/friend_circle.dart';
import 'package:arkada/data/models/my_place.dart';
import 'package:arkada/data/models/user_status.dart';
import 'package:arkada/data/repositories/status_repository.dart';
import 'package:arkada/features/auth/login_screen.dart';
import 'package:arkada/features/chat/direct_chat_screen.dart';
import 'package:arkada/features/friends/circles_screen.dart';
import 'package:arkada/features/friends/friend_sheet.dart';
import 'package:arkada/features/friends/friends_screen.dart';
import 'package:arkada/features/friends/invite_sheet.dart';
import 'package:arkada/features/legal/consent_screen.dart';
import 'package:arkada/features/map/home_map_screen.dart';
import 'package:arkada/features/meetups/meetup_chat_screen.dart';
import 'package:arkada/features/onboarding/intro_screen.dart';
import 'package:arkada/features/settings/appearance_setting.dart';
import 'package:arkada/features/settings/day_history_screen.dart';
import 'package:arkada/features/settings/offline_maps_screen.dart';
import 'package:arkada/features/settings/places_screen.dart';
import 'package:arkada/core/map_style/map_theme.dart';
import 'package:arkada/state/circles.dart';
import 'package:arkada/widgets/map_theme_preview.dart' show hexColor;
import 'package:arkada/features/meetups/create_meetup_sheet.dart';
import 'package:arkada/features/meetups/meetup_detail_screen.dart';
import 'package:arkada/features/meetups/meetups_screen.dart';
import 'package:arkada/features/navigation/navigation_screen.dart';
import 'package:arkada/features/places/place_search_screen.dart';
import 'package:arkada/features/settings/settings_screen.dart';
import 'package:arkada/features/sharing/battery_guide.dart';
import 'package:arkada/features/status/status_sheet.dart';
import 'package:arkada/state/day_history.dart';
import 'package:arkada/state/location_tracker.dart';
import 'package:arkada/state/places.dart';
import 'package:arkada/state/providers.dart';
import 'package:arkada/state/viewer_watch.dart';
import 'package:cloud_firestore/cloud_firestore.dart' show Timestamp;
import 'package:flutter/foundation.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_riverpod/misc.dart' show Override;
import 'package:flutter_test/flutter_test.dart';
import 'package:maplibre_gl/maplibre_gl.dart' hide LocationSource;

import '../widgets/helpers.dart';
import '../widgets/fake_map_platform.dart';

class _QuietLocation implements LocationSource {
  @override
  Future<LocationAccess> checkAccess() async => LocationAccess.whileInUse;
  @override
  Future<LocationAccess> requestAccess({bool background = false}) async =>
      LocationAccess.whileInUse;
  @override
  Future<void> openSettings() async {}
  @override
  Future<void> openLocationSettings() async {}
  @override
  Future<LocationSample?> current() async => null;
  @override
  Stream<LocationSample> samples({
    required bool background,
    required int distanceFilterM,
    required String notificationTitle,
    required String notificationText,
  }) =>
      const Stream.empty();
}

/// Konum izni kalıcı olarak reddedilmiş (boş durum şeritleri için).
class _DeniedLocation extends _QuietLocation {
  @override
  Future<LocationAccess> checkAccess() async => LocationAccess.deniedForever;
  @override
  Future<LocationAccess> requestAccess({bool background = false}) async =>
      LocationAccess.deniedForever;
}

/// Konumum belli (rota hesaplansın diye): Ayşe'ye ~900 m.
class _WithMe extends ConsumerStatefulWidget {
  const _WithMe(this.child);

  final Widget child;

  @override
  ConsumerState<_WithMe> createState() => _WithMeState();
}

class _WithMeState extends ConsumerState<_WithMe> {
  @override
  void initState() {
    super.initState();
    // Ağaç kurulurken sağlayıcı değiştirilemez: bir sonraki adımda.
    Future(() => ref.read(locationTrackerProvider.notifier).injectSample(LocationSample(
          point: const GeoPoint(40.9840, 29.0230),
          time: DateTime.now(),
          speedMps: 8,
          accuracyM: 5,
        )));
  }

  @override
  Widget build(BuildContext context) => widget.child;
}

/// Canlı yönlendirme (D147): konum ve rota gelince "Başlat"a basılmış gibi.
final _guidingKey = GlobalKey<NavigationScreenState>();

class _Guiding extends StatefulWidget {
  const _Guiding();

  @override
  State<_Guiding> createState() => _GuidingState();
}

class _GuidingState extends State<_Guiding> {
  @override
  void initState() {
    super.initState();
    Future<void>.delayed(const Duration(seconds: 2), () {
      _guidingKey.currentState?.debugStartGuidance();
    });
  }

  @override
  Widget build(BuildContext context) =>
      _WithMe(NavigationScreen.place(key: _guidingKey, place: _guidePlace));
}

final _guidePlace = Place(
  name: 'Moda Sahili',
  point: const GeoPoint(40.9790, 29.0260),
  category: 'park',
);

Future<void> _walking(TestEnv env) => env.prefs.setString('mapMode', 'walking');

/// Alt sayfayı uygulamadaki gibi: haritanın üstünde, köşeleri yuvarlak.
class _AsSheet extends StatelessWidget {
  const _AsSheet(this.child);

  final Widget child;

  @override
  Widget build(BuildContext context) => Scaffold(
        backgroundColor: const Color(0xFFF3EEE4),
        body: Align(
          alignment: Alignment.bottomCenter,
          child: Material(
            color: Theme.of(context).colorScheme.surfaceContainerLow,
            elevation: 1,
            shape: const RoundedRectangleBorder(
              borderRadius: BorderRadius.vertical(top: Radius.circular(28)),
            ),
            child: Padding(
              padding: const EdgeInsets.only(top: 22),
              child: child,
            ),
          ),
        ),
      );
}

typedef _Shot = ({
  bool signedIn,
  Widget Function() build,
  Future<void> Function(TestEnv env)? prepare,
});

Future<void> _availableWithReply(TestEnv env) async {
  final statuses = StatusRepository(env.db);
  await statuses.set('u_demo', emoji: '🙋', preset: StatusPreset.available, hours: 3);
  final mine = UserStatus.fromMap('u_demo', (await env.db.doc('statuses/u_demo').get()).data()!);
  await statuses.reply('u_demo', 'u_ayse', mine);
}

Future<void> _noFriends(TestEnv env) async {
  for (final d in (await env.db.collection('users/u_demo/friends').get()).docs) {
    await d.reference.delete();
  }
  await env.db.doc('friendRequests/u_deniz_u_demo').delete();
}

const _kadikoy = GeoPoint(40.9903, 29.0275);

Future<void> _allPills(TestEnv env) async {
  await _noFriends(env);
  await env.prefs.setBool('ghost', true);
  await StatusRepository(env.db)
      .set('u_demo', emoji: '🙋', preset: StatusPreset.available, hours: 3);
}

/// Deniz ve Burak yeni izleyici: haritada uyarı şeridi (D71).
/// Gece harita teması (D87, D88) + durum ve "Geliyorum" şeridi.
Future<void> _nightMap(TestEnv env) async {
  await env.prefs.setString('mapTheme', 'night');
  await _availableWithReply(env);
}

Future<void> _newViewers(TestEnv env) async {
  final seeded = (await env.db.collection('users/u_demo/friends').get()).docs;
  await env.prefs.setStringList(ViewerWatch.knownKey('u_demo'), [for (final d in seeded) d.id]);
  await env.prefs.setInt(
    ViewerWatch.sinceKey('u_demo'),
    DateTime.now().subtract(const Duration(days: 2)).millisecondsSinceEpoch,
  );
  for (final uid in ['u_deniz', 'u_burak']) {
    await env.db.doc('users/u_demo/friends/$uid').set({
      'since': Timestamp.now(),
      'shareLocation': true,
    });
  }
}

/// Bugün (D115): evde bir saat, 1 km yürüyüş, kafede yarım saat; ev kayıtlı.
Future<void> _dayHistory(TestEnv env) async {
  final n = DateTime.now();
  final t0 = DateTime(n.year, n.month, n.day, 8);
  const home = GeoPoint(40.9876, 29.0287);
  final cafe = offsetMeters(home, 600, 800);
  await env.prefs.setString(MyPlaces.keyFor('u_demo'), encodePlaces({PlaceKind.home: home}));
  await env.prefs.setBool(DayHistoryNotifier.onKey('u_demo'), true);
  await env.prefs.setString(DayHistoryNotifier.dayPrefix('u_demo') + DayHistory.dayKey(t0), DayHistory.encode([
    TrackPoint(t0, home),
    TrackPoint(t0.add(const Duration(hours: 1)), offsetMeters(home, 10, 10)),
    for (var i = 1; i <= 20; i++)
      TrackPoint(t0.add(Duration(hours: 1, minutes: i)), offsetMeters(home, 30.0 * i, 40.0 * i)),
    TrackPoint(t0.add(const Duration(hours: 1, minutes: 50)), cafe),
  ]));
  final y = DateTime(n.year, n.month, n.day - 1, 18);
  await env.prefs.setString(DayHistoryNotifier.dayPrefix('u_demo') + DayHistory.dayKey(y),
      DayHistory.encode([TrackPoint(y, home), TrackPoint(y.add(const Duration(minutes: 3)), cafe)]));
}

/// İki çember (D124): Aile (Ayşe, Zeynep) ve Okul (Mehmet).
Future<void> _circles(TestEnv env) => env.prefs.setString(
      MyCircles.keyFor('u_demo'),
      encodeCircles([
        const FriendCircle(id: 'c1', name: 'Aile', emoji: '👪', members: {'u_ayse', 'u_zeynep'}),
        const FriendCircle(id: 'c2', name: 'Okul', emoji: '🎓', members: {'u_mehmet'}),
      ]),
    );

/// Bazı görüntülerin kendine özgü ortamı.
final _shotOverrides = <String, List<Override> Function()>{
  '16_harita_seritler': () => [
        locationSourceProvider.overrideWithValue(_DeniedLocation()),
        onlineProvider.overrideWith((ref) => Stream.value(false)),
      ],
};

final _shots = <String, _Shot>{
  // Karşılama sayfaları (D85), girişten önce.
  for (var p = 0; p < IntroScreen.pageCount; p++)
    '00_karsilama_${p + 1}': (
      signedIn: false,
      build: () => IntroScreen(initialPage: p),
      prepare: null,
    ),
  '01_giris': (signedIn: false, build: () => const LoginScreen(), prepare: null),
  '02_harita': (signedIn: true, build: () => const HomeMapScreen(), prepare: _availableWithReply),
  '03_arkadaslar': (signedIn: true, build: () => const FriendsScreen(), prepare: null),
  '04_arkadas_karti': (
    signedIn: true,
    build: () => const _AsSheet(FriendSheet(uid: 'u_mehmet')),
    prepare: null,
  ),
  '05_davet': (signedIn: true, build: () => const _AsSheet(InviteSheet()), prepare: null),
  '06_durum': (signedIn: true, build: () => const _AsSheet(StatusSheet()), prepare: null),
  '07_bulusmalar': (signedIn: true, build: () => const MeetupsScreen(), prepare: null),
  '08_bulusma': (
    signedIn: true,
    build: () => const MeetupDetailScreen(meetupId: 'm_kahve'),
    prepare: null,
  ),
  '09_yer_arama': (
    signedIn: true,
    build: () => const PlaceSearchScreen(near: _kadikoy, mapCenter: _kadikoy),
    prepare: null,
  ),
  '10_ayarlar': (signedIn: true, build: () => const SettingsScreen(), prepare: null),
  '11_acik_riza': (signedIn: true, build: () => const ConsentScreen(), prepare: null),
  '12_arkadaslar_bos': (signedIn: true, build: () => const FriendsScreen(), prepare: _noFriends),
  '13_yaris': (
    signedIn: true,
    build: () => const MeetupDetailScreen(meetupId: 'r1'),
    prepare: seedRaceMeetup,
  ),
  // Araç tutucusunda telefon çoğu zaman yatay (D70).
  '15_navigasyon': (
    signedIn: true,
    build: () => const NavigationScreen.friend(uid: 'u_ayse'),
    prepare: null,
  ),
  // En kalabalık harita: hayalet, durum, arkadaşsız, izinsiz, çevrimdışı.
  '16_harita_seritler': (
    signedIn: true,
    build: () => const HomeMapScreen(),
    prepare: _allPills,
  ),
  '17_navigasyon_rota': (
    signedIn: true,
    build: () => const _WithMe(NavigationScreen.friend(uid: 'u_ayse')),
    prepare: null,
  ),
  // Canlı yönlendirme (D147): üst bant, kalan süre, tahmini adım, Bitir.
  '28_canli_yonlendirme': (
    signedIn: true,
    build: () => const _Guiding(),
    prepare: _walking,
  ),
  '14_bulusma_olustur': (
    signedIn: true,
    build: () => const _AsSheet(CreateMeetupSheet(point: _kadikoy)),
    prepare: null,
  ),
  '18_yeni_izleyici': (signedIn: true, build: () => const HomeMapScreen(), prepare: _newViewers),
  '20_harita_gece': (signedIn: true, build: () => const HomeMapScreen(), prepare: _nightMap),
  // Ayarlar → Bugün: rota çizimi, özet, duraklar (D115); Yerlerim (D111).
  '21_bugun': (signedIn: true, build: () => const DayHistoryScreen(), prepare: _dayHistory),
  '22_yerlerim': (signedIn: true, build: () => const PlacesScreen(), prepare: _dayHistory),
  // Buluşma sohbeti (D122): demo mesajları, hazır yanıtlar.
  '23_bulusma_sohbeti': (
    signedIn: true,
    build: () => const MeetupChatScreen(meetupId: 'm_kahve'),
    prepare: null,
  ),
  // Çemberler (D124): bir çember (üyeler, toplu paylaşım) ve çipli arkadaş listesi.
  '24_cember': (signedIn: true, build: () => const CircleScreen(id: 'c1'), prepare: _circles),
  '25_arkadaslar_cember': (signedIn: true, build: () => const FriendsScreen(), prepare: _circles),
  // Birebir sohbet (D130): başlıkta Ayşe, demo mesajları, hazır yanıtlar.
  '26_birebir_sohbet': (
    signedIn: true,
    build: () => const DirectChatScreen(peer: 'u_ayse'),
    prepare: null,
  ),
  // Ayarlar → Çevrimdışı harita (D151): boş liste, indirme düğmesi, boyut tahmini.
  '29_cevrimdisi_harita': (signedIn: true, build: () => const OfflineMapsScreen(), prepare: null),
  // Pil tasarrufu adımları (D131), Xiaomi telefonda.
  '27_pil_rehberi': (
    signedIn: true,
    build: () => const _AsSheet(BatteryGuideSheet(vendor: PhoneVendor.xiaomi)),
    prepare: null,
  ),
  // Ayarlar → Görünüm: uygulama teması, harita teması kartları, otomatik gece (D87).
  '19_gorunum': (
    signedIn: true,
    build: () => const Scaffold(
      body: SafeArea(child: SingleChildScrollView(child: Card(child: AppearanceSetting()))),
    ),
    prepare: null,
  ),
};

/// Flutter SDK'nın kökü: `flutter test` FLUTTER_ROOT'u verir; yoksa test
/// çalıştırıcısının yolundan (`bin/cache/artifacts/engine/PLATFORM/`).
String _flutterRoot() {
  final env = Platform.environment['FLUTTER_ROOT'];
  if (env != null && env.isNotEmpty) return env;
  var dir = File(Platform.resolvedExecutable).parent;
  for (var i = 0; i < 5; i++) {
    dir = dir.parent;
  }
  return dir.path;
}

/// Yazı tiplerini yükler; bulunamazsa nedenini döndürür (test atlanır).
Future<String?> _loadFonts() async {
  final root = _flutterRoot();
  final material = '$root/bin/cache/artifacts/material_fonts';
  final emoji = '$root/engine/src/flutter/txt/third_party/fonts/NotoColorEmoji.ttf';
  final families = {
    // Uygulamanın yazı tipi (D103): repodaki sabit kalınlıklar.
    'Nunito': [
      for (final w in ['Regular', 'Medium', 'SemiBold', 'Bold', 'ExtraBold']) 'assets/fonts/Nunito-$w.ttf',
    ],
    'Roboto': [
      for (final w in ['Thin', 'Light', 'Regular', 'Medium', 'Bold', 'Black']) '$material/Roboto-$w.ttf',
    ],
    'MaterialIcons': ['$material/MaterialIcons-Regular.otf'],
    'NotoColorEmoji': [emoji],
  };
  // Ok, onay işareti gibi simgeler: telefonda sistemin yedek yazı tipinden
  // gelir. Makinede DejaVu varsa (Ubuntu'da var) yüklenir; yoksa bu simgeler
  // kutucuk görünür ama test düşmez.
  const dejavu = '/usr/share/fonts/truetype/dejavu/DejaVuSans.ttf';
  if (File(dejavu).existsSync()) {
    await (FontLoader('DejaVuSans')
          ..addFont(Future.value(ByteData.sublistView(File(dejavu).readAsBytesSync()))))
        .load();
  }
  for (final MapEntry(key: family, value: paths) in families.entries) {
    final missing = paths.where((p) => !File(p).existsSync()).toList();
    if (missing.isNotEmpty) return '$family bulunamadı: ${missing.first}';
    final loader = FontLoader(family);
    for (final p in paths) {
      loader.addFont(Future.value(ByteData.sublistView(File(p).readAsBytesSync())));
    }
    await loader.load();
  }
  return null;
}

/// Android'de emoji ve simgeler sistemin yedek yazı tiplerinden gelir; testte
/// bunu yapan yok.
const _fallback = ['NotoColorEmoji', 'DejaVuSans'];
ThemeData _withEmoji(ThemeData t) => t.copyWith(
      textTheme: t.textTheme.apply(fontFamilyFallback: _fallback),
      primaryTextTheme: t.primaryTextTheme.apply(fontFamilyFallback: _fallback),
    );

/// Bilerek tek/iki satıra kısaltılan metinler (gerekçeleriyle). Burada olmayan
/// bir metin kesilirse test başarısız olur.
final _mayEllipsize = <String, String>{
  // Yer adresleri Photon'dan gelir, uzunluğu bilinmez; listede iki satır.
  'Bahariye': 'yer arama listesinde adres',
};

void main() {
  String? skipReason;

  setUpAll(() async {
    skipReason = await _loadFonts();
    if (skipReason != null) {
      // CI'daki Flutter kurulumunda yazı tipi yoksa testler atlanır, düşmez.
      debugPrint('Gerçek yazı tipi testleri atlandı: $skipReason');
    }
  });

  setUp(rootBundle.clear);

  // Dikey ve yatay (D70: araç tutucusu, yatay klavye). Yatay görüntüler
  // build/screenshots/<dil>/yatay/ altına. Koyu tema (D77) dikey ve Türkçe:
  // build/screenshots/tr/koyu/ altına.
  for (final (landscape, dark) in [(false, false), (true, false), (false, true)]) {
    for (final lang in dark ? ['tr'] : ['tr', 'en']) {
    for (final MapEntry(key: name, value: shot) in _shots.entries) {
      final variant = [if (landscape) 'yatay', if (dark) 'koyu tema'].join(', ');
      testWidgets('gerçek yazı tipi: $name ($lang${variant.isEmpty ? '' : ', $variant'})', (tester) async {
        if (skipReason != null) return;
        tester.view.physicalSize = landscape ? const Size(2400, 1080) : const Size(1080, 2400);
        tester.view.devicePixelRatio = 2.625;
        addTearDown(tester.view.reset);
        // Gölgeler gerçek çizilsin (test ortamı yerine düz siyah çizgi çiziyor)
        // ve klavye odak çerçevesi çıkmasın: telefondaki gibi. Gölge ayarı test
        // gövdesi bitmeden geri alınmalı (Flutter bunu denetliyor).
        debugDisableShadows = false;
        try {
          final folder = landscape ? 'yatay/' : (dark ? 'koyu/' : '');
          await _shoot(tester, lang, '$folder$name', shot, dark: dark);
        } finally {
          debugDisableShadows = true;
        }
      });
    }
    }
  }
}

Future<void> _shoot(
  WidgetTester tester,
  String lang,
  String name,
  _Shot shot, {
  bool dark = false,
}) async {
        FocusManager.instance.highlightStrategy = FocusHighlightStrategy.alwaysTouch;
        addTearDown(() => FocusManager.instance.highlightStrategy = FocusHighlightStrategy.automatic);
        final previousMap = MapLibrePlatform.createInstance;
        // Harita yerine düz zemin: haritanın temasının zemin rengi (D87).
        final ground = name.endsWith('_gece') ? MapPalette.night.background : '#F3EEE4';
        MapLibrePlatform.createInstance = () => FakeMapPlatform(background: hexColor(ground));
        addTearDown(() => MapLibrePlatform.createInstance = previousMap);

        final env = await TestEnv.create(locale: lang);
        await env.prefs.setBool('onboardingDone', true);
        await shot.prepare?.call(env);
        if (shot.signedIn) await env.auth.signInWithEmail('demo@arkada.app', 'demo1234');
        final boundary = GlobalKey();
        await tester.pumpWidget(RepaintBoundary(
          key: boundary,
          child: env.wrap(
            shot.build(),
            locale: lang,
            theme: (t) => _withEmoji(dark ? buildTheme(Brightness.dark) : t),
            overrides: _shotOverrides[name.split('/').last]?.call() ??
                [locationSourceProvider.overrideWithValue(_QuietLocation())],
          ),
        ));
        final spinner = find.byType(CircularProgressIndicator);
        for (var i = 0; i < 40; i++) {
          await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 30)));
          await tester.pump(const Duration(milliseconds: 100));
          if (i > 10 && spinner.evaluate().isEmpty) break;
        }
        await tester.pump(const Duration(seconds: 1));
        expect(tester.takeException(), isNull, reason: 'taşma ya da hata');

        final cut = [
          for (final p in tester.allRenderObjects.whereType<RenderParagraph>())
            if (p.didExceedMaxLines) p.text.toPlainText(),
        ].where((t) => !_mayEllipsize.keys.any(t.contains)).toList();
        expect(cut, isEmpty, reason: 'gerçek yazı tipiyle "…" ile kesilen metin');

        await tester.runAsync(() async {
          final render = boundary.currentContext!.findRenderObject()! as RenderRepaintBoundary;
          final image = await render.toImage(pixelRatio: tester.view.devicePixelRatio);
          final png = await image.toByteData(format: ui.ImageByteFormat.png);
          image.dispose();
          final file = File('build/screenshots/$lang/$name.png')..parent.createSync(recursive: true);
          file.writeAsBytesSync(png!.buffer.asUint8List());
        });
        // Bildirim ve animasyon zamanlayıcıları bitsin.
        await tester.pump(const Duration(seconds: 10));
}
