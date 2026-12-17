// Uçtan uca test: uygulamayı GERÇEK bir Android cihaz/emülatörde (mock arka uç)
// açar; haritanın gerçekten çizildiğini (OpenFreeMap vektör karoları, avatarlar,
// 3B binalar, rota çizgisi, buluşma iğnesi) MapLibre'ye "ekranda ne çizili?"
// diye sorarak doğrular ve ana akışların hepsini dener.
//
// Çalıştırma:  flutter test integration_test/app_test.dart -d <cihaz-id>
// CI:          .github/workflows/e2e.yml (Android emülatörü + ekran görüntüleri)
//
// `E2E_CHECKPOINT:<ad>` satırları CI betiğine "şimdi ekran görüntüsü al" der.
// Hata olursa test durmaz; hepsini toplar, sonda tek seferde raporlar.

import 'dart:async';
import 'dart:convert' show base64Encode;
import 'dart:developer' show Timeline;
import 'dart:io' show Platform;
import 'dart:math' as math;
import 'dart:typed_data';

import 'package:arkada/core/backend/backend.dart';
import 'package:arkada/core/config/app_config.dart' show BackendMode;
import 'package:arkada/core/device/battery_optimization.dart';
import 'package:arkada/core/geo/approx_grid.dart';
import 'package:arkada/core/geo/geo.dart';
import 'package:arkada/core/location/location_source.dart';
import 'package:arkada/core/location/upload_policy.dart';
import 'package:arkada/core/map_style/height_grid.dart';
import 'package:arkada/core/map_style/map_style.dart';
import 'package:arkada/core/map_style/offline_maps.dart';
import 'package:arkada/data/models/app_user.dart';
import 'package:arkada/data/models/meetup.dart';
import 'package:arkada/features/chat/direct_chat_screen.dart';
import 'package:arkada/features/friends/friend_sheet.dart';
import 'package:arkada/features/friends/friends_screen.dart';
import 'package:arkada/features/legal/consent_screen.dart';
import 'package:arkada/features/onboarding/intro_screen.dart';
import 'package:arkada/features/map/home_map_screen.dart';
import 'package:arkada/features/map/map_layers.dart';
import 'package:arkada/features/meetups/meetups_screen.dart';
import 'package:arkada/features/meetups/meetup_detail_screen.dart';
import 'package:arkada/features/navigation/navigation_screen.dart';
import 'package:arkada/features/places/place_search_screen.dart';
import 'package:arkada/features/places/place_sheet.dart';
import 'package:arkada/features/settings/settings_screen.dart';
import 'package:arkada/features/settings/visibility_screen.dart';
import 'package:arkada/features/status/status_sheet.dart';
import 'package:arkada/main.dart' as app;
import 'package:arkada/state/location_tracker.dart';
import 'package:arkada/state/providers.dart';
import 'package:arkada/widgets/avatar_renderer.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter/scheduler.dart';
import 'package:flutter/services.dart' show rootBundle;
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:cloud_firestore/cloud_firestore.dart' show GetOptions, Source, Timestamp;
import 'package:flutter_test/flutter_test.dart';
import 'package:integration_test/integration_test.dart';
import 'package:maplibre_gl/maplibre_gl.dart' hide LocationSource;

import 'png_decode.dart';

/// Kadıköy (seed merkezi). Sahte GPS buradan başlar.
const _start = GeoPoint(40.9876, 29.0287);

class FakeLocationSource implements LocationSource {
  FakeLocationSource(this.position);

  GeoPoint position;

  /// Konum izni (şerit testi için kapatılabilir, D64). İstenince verilir.
  LocationAccess access = LocationAccess.always;
  final _samples = StreamController<LocationSample>.broadcast();

  LocationSample _sample() =>
      LocationSample(point: position, time: DateTime.now(), accuracyM: 5);

  @override
  Future<LocationAccess> checkAccess() async => access;

  @override
  Future<LocationAccess> requestAccess({bool background = false}) async =>
      access = LocationAccess.always;

  @override
  Future<void> openSettings() async {}
  @override
  Future<void> openLocationSettings() async {}

  @override
  Future<LocationSample?> current() async => _sample();

  @override
  Stream<LocationSample> samples({
    required bool background,
    required int distanceFilterM,
    required String notificationTitle,
    required String notificationText,
  }) => _samples.stream;

  void moveTo(GeoPoint p) {
    position = p;
    _samples.add(_sample());
  }
}

/// Hataları toplar; test sonunda hepsi birden raporlanır.
class Checks {
  final failures = <String>[];
  final passed = <String>[];

  void check(String name, bool ok, [String detail = '']) {
    final line = detail.isEmpty ? name : '$name ($detail)';
    if (ok) {
      passed.add(line);
      debugPrint('E2E_PASS: $line');
    } else {
      failures.add(line);
      debugPrint('E2E_FAIL: $line');
    }
  }
}

Future<void> pumpFor(WidgetTester t, Duration d) async {
  final end = DateTime.now().add(d);
  while (DateTime.now().isBefore(end)) {
    await t.pump(const Duration(milliseconds: 100));
  }
}

/// Uygulama arka plandayken kare çizilmez (`pump` orada takılır): ön
/// plandayken kare çizerek, arka plandayken yalnızca bekleyerek yoklar.
Future<bool> waitLifecycle(
  WidgetTester t,
  bool Function() cond, {
  Duration timeout = const Duration(seconds: 40),
}) async {
  final end = DateTime.now().add(timeout);
  while (DateTime.now().isBefore(end)) {
    if (cond()) return true;
    if (SchedulerBinding.instance.framesEnabled) {
      await t.pump(const Duration(milliseconds: 250));
    } else {
      await Future<void>.delayed(const Duration(milliseconds: 250));
    }
  }
  return cond();
}

/// [cond] doğru olana kadar kare çizerek bekler. Zaman aşımında false döner.
Future<bool> waitUntil(
  WidgetTester t,
  FutureOr<bool> Function() cond, {
  Duration timeout = const Duration(seconds: 30),
  Duration step = const Duration(milliseconds: 250),
}) async {
  final end = DateTime.now().add(timeout);
  while (true) {
    try {
      if (await cond()) return true;
    } catch (e) {
      debugPrint('E2E_WARN: condition threw: $e');
    }
    if (DateTime.now().isAfter(end)) return false;
    await t.pump(step);
  }
}

/// Ekran görüntüsü anı. [before], ekran oturduktan sonra (sayfa geçişleri
/// bitmiş), görüntü alınmadan hemen önce çalışır.
Future<void> checkpoint(
  WidgetTester t,
  String name, {
  Future<void> Function()? before,
}) async {
  await pumpFor(t, const Duration(milliseconds: 1200));
  if (before != null) await before();
  debugPrint('E2E_CHECKPOINT:$name');
  // CI betiği bu sırada `adb screencap` alır.
  await pumpFor(t, const Duration(milliseconds: 3500));
}

/// MapLibre ekran koordinatlarının mantıksal piksel başına birimi. maplibre_gl
/// 0.28'den beri her platformda mantıksal nokta; önce Android'de fiziksel
/// pikseldi (D84).
double mapUnitsPerLogicalPixel(WidgetTester t) => 1.0;

Rect screenRect(WidgetTester t) {
  final s = t.view.physicalSize / t.view.devicePixelRatio;
  final k = mapUnitsPerLogicalPixel(t);
  return Rect.fromLTWH(0, 0, s.width * k, s.height * k);
}

Future<List<Map<dynamic, dynamic>>> rendered(
  WidgetTester t,
  MapLibreMapController c,
  List<String> layers,
) async {
  try {
    final f = await c.queryRenderedFeaturesInRect(screenRect(t), layers, null);
    return [
      for (final x in f)
        if (x is Map) x,
    ];
  } catch (e) {
    debugPrint('E2E_WARN: query $layers failed: $e');
    return const [];
  }
}

Future<int> count(
  WidgetTester t,
  MapLibreMapController c,
  List<String> layers,
) async => (await rendered(t, c, layers)).length;

/// Bir harita öğesinin [lng, lat] konumu (sorgu sonucundan).
List<double>? lngLatOf(Map<dynamic, dynamic> f) {
  final coords = (f['geometry'] as Map?)?['coordinates'];
  if (coords is List && coords.length >= 2) {
    return [(coords[0] as num).toDouble(), (coords[1] as num).toDouble()];
  }
  return null;
}

/// Haritadaki bir noktanın ekrandaki yeri, fiziksel piksel (CI betiğinin
/// ekran görüntüsünde bakacağı yer).
Future<Offset?> screenPhysical(
  WidgetTester t,
  MapLibreMapController c,
  List<double> lngLat,
) async {
  try {
    final p = await c.toScreenLocation(LatLng(lngLat[1], lngLat[0]));
    final dpr = t.view.devicePixelRatio;
    final k = mapUnitsPerLogicalPixel(t);
    final origin = t.getTopLeft(find.byType(MapLibreMap).first) * dpr;
    return origin + Offset(p.x / k * dpr, p.y / k * dpr);
  } catch (e) {
    debugPrint('E2E_WARN: toScreenLocation failed: $e');
    return null;
  }
}

/// CI'a [title] başlıklı buluşma iğnesinin ekranda nereye çizilmesi
/// gerektiğini bildirir: betik [shot] ekran görüntüsünde orada iğnenin pembe
/// damlasını arar (scripts/ci/pin_check.py). Harita sorgusu iğneyi bulsa da
/// ekrandaki görüntü donmuş olabilir (DECISIONS D36). Başka pembe şeylerin
/// (kendi avatarımın halkası, diğer iğneler) ve iğneyi örtebilecek
/// avatarların kutuları sayıma katılmasın diye ayrıca bildirilir.
Future<void> announcePin(
  WidgetTester t,
  MapLibreMapController c,
  String shot,
  String title,
) async {
  if (!Platform.isAndroid) return;
  // Sayfa geçişi sürerken harita ekranda kaymış olur (örn. geri dönüşte
  // %25 soldan kayarak gelir): haritanın sol üst köşesi yerine oturana kadar
  // bekle, yoksa iğnenin yeri yanlış hesaplanır.
  final map = find.byType(MapLibreMap).first;
  for (var i = 0; i < 30 && t.getTopLeft(map).distance > 0.5; i++) {
    await t.pump(const Duration(milliseconds: 100));
  }
  if (t.getTopLeft(map).distance > 0.5) {
    debugPrint('E2E_INFO: $shot: harita yerinde değil: ${t.getTopLeft(map)}');
  }
  Offset? pin;
  final avoid = <Rect>[];
  for (final f in await rendered(t, c, [MapLayers.meetupLayer])) {
    final ll = lngLatOf(f);
    final p = ll == null ? null : await screenPhysical(t, c, ll);
    if (p == null) continue;
    if (pin == null && '${(f['properties'] as Map?)?['title']}' == title) {
      pin = p;
      continue;
    }
    // 128 px'lik iğne görseli × 0,7; alt ortası noktada.
    avoid.add(Rect.fromLTRB(p.dx - 46, p.dy - 92, p.dx + 46, p.dy + 2));
  }
  for (final f in await rendered(t, c, [MapLayers.peopleLayer])) {
    final ll = lngLatOf(f);
    final p = ll == null ? null : await screenPhysical(t, c, ll);
    if (p == null) continue;
    // 128 px'lik avatar × 0,75; alt ortası noktada.
    avoid.add(Rect.fromLTRB(p.dx - 49, p.dy - 98, p.dx + 49, p.dy + 2));
  }
  if (pin == null) {
    debugPrint('E2E_INFO: $shot: "$title" iğnesi ekranda sorgulanamadı');
    return;
  }
  final box = Rect.fromLTRB(pin.dx - 40, pin.dy - 95, pin.dx + 40, pin.dy + 3);
  for (final r in avoid.where(box.overlaps)) {
    debugPrint(
      'E2E_PINAVOID:$shot:${r.left.round()}:${r.top.round()}'
      ':${r.right.round()}:${r.bottom.round()}',
    );
  }
  debugPrint('E2E_PIN:$shot:${pin.dx.round()}:${pin.dy.round()}');
}

/// Haritadaki kişi avatarlarının konumları (uid → [lng, lat]).
Future<Map<String, List<double>>> peoplePositions(
  WidgetTester t,
  MapLibreMapController c,
) async {
  final out = <String, List<double>>{};
  for (final f in await rendered(t, c, [MapLayers.peopleLayer])) {
    final props = f['properties'] as Map?;
    final geom = f['geometry'] as Map?;
    final uid = props?['uid'];
    final coords = geom?['coordinates'];
    if (uid is String && coords is List && coords.length >= 2) {
      out[uid] = [(coords[0] as num).toDouble(), (coords[1] as num).toDouble()];
    }
  }
  return out;
}

List<String> styleLayerIds() => [
  for (final l in const MapStyleBuilder().build()['layers'] as List)
    (l as Map)['id'] as String,
];

Future<Map<String, int>> layerCounts(
  WidgetTester t,
  MapLibreMapController c,
) async {
  final out = <String, int>{};
  for (final id in styleLayerIds()) {
    if (id == 'background') continue;
    out[id] = await count(t, c, [id]);
  }
  debugPrint(
    'E2E_LAYERS: ${out.entries.map((e) => '${e.key}=${e.value}').join(' ')}',
  );
  return out;
}

int sumWhere(Map<String, int> m, bool Function(String) test) => m.entries
    .where((e) => test(e.key))
    .fold(0, (a, e) => a + math.max(0, e.value));

Future<bool> tapIfPresent(WidgetTester t, Finder f) async {
  if (f.evaluate().isEmpty) return false;
  await t.tap(f.first, warnIfMissed: false);
  await pumpFor(t, const Duration(milliseconds: 600));
  return true;
}

/// Bir düğmenin ekrandaki merkezini fiziksel piksel olarak yazar. CI'daki
/// release APK duman testi aynı yere `adb shell input tap` ile dokunur
/// (Flutter düğmeleri uiautomator'a güvenilir şekilde görünmüyor).
void reportCoord(WidgetTester t, String name, Finder f) {
  if (f.evaluate().isEmpty) return;
  final c = t.getCenter(f.first);
  final dpr = t.view.devicePixelRatio;
  final s = t.view.physicalSize;
  debugPrint(
    'E2E_COORD:$name:${(c.dx * dpr).round()}:${(c.dy * dpr).round()}'
    ':${s.width.round()}:${s.height.round()}',
  );
}

/// Bir PNG'yi CI günlüğüne parça parça yazar (`E2E_PNG:<ad>:<i>:<n>:<base64>`);
/// CI betiği parçaları birleştirip dosyaya ve ekran görüntülerine ekler.
void dumpPng(String name, Uint8List png) {
  final b64 = base64Encode(png);
  const chunk = 3000;
  final n = (b64.length / chunk).ceil();
  for (var i = 0; i < n; i++) {
    final part = b64.substring(
      i * chunk,
      math.min(b64.length, (i + 1) * chunk),
    );
    debugPrint('E2E_PNG:$name:${i + 1}:$n:$part');
  }
}

int _diff(List<int> p, Color c) =>
    (p[0] - (c.r * 255).round()).abs() +
    (p[1] - (c.g * 255).round()).abs() +
    (p[2] - (c.b * 255).round()).abs();

String _rgba(List<int> p) => 'rgba(${p.join(',')})';

/// Haritada kullanılan avatar PNG'sini piksel piksel denetler: saydam köşe,
/// beyaz kenarlık, pastel zemin, ortada emoji/baş harf, büyük siyah alan yok.
/// (Bu hatalar emülatörde GPU'daki ekran dışı çizimden çıkmıştı.)
void inspectAvatar(
  Checks checks,
  String label,
  Uint8List png,
  Color bg, {
  required bool emoji,
}) {
  final img = decodePng(png);
  checks.check(
    '$label: 128×128 PNG',
    img.width == 128 && img.height == 128,
    '${img.width}×${img.height}',
  );
  const cx = 64.0, cy = 60.0, r = 50.0;
  final corner = img.at(1, 1);
  checks.check('$label: köşe saydam', corner[3] < 10, _rgba(corner));
  final ring = img.at(cx - r - 3, cy);
  checks.check(
    '$label: beyaz kenarlık',
    ring[3] > 235 && ring[0] > 235 && ring[1] > 235 && ring[2] > 235,
    _rgba(ring),
  );
  // Yazının/emojinin üstünde kalan bir nokta.
  final fill = img.at(cx, cy - r * 0.8);
  checks.check(
    '$label: pastel zemin rengi',
    fill[3] > 245 && _diff(fill, bg) < 36,
    '${_rgba(fill)} beklenen ${bg.toARGB32().toRadixString(16)}',
  );
  var black = 0, mark = 0;
  final text = const Color(0xFF5B4B63);
  for (var y = 0; y < img.height; y++) {
    for (var x = 0; x < img.width; x++) {
      final p = img.at(x, y);
      if (p[3] > 200 && p[0] < 50 && p[1] < 50 && p[2] < 50) black++;
      final d = math.sqrt((x - cx) * (x - cx) + (y - cy) * (y - cy));
      if (d < r * 0.6 && p[3] > 200) {
        if (emoji ? _diff(p, bg) > 60 : _diff(p, text) < 70) mark++;
      }
    }
  }
  checks.check('$label: siyah leke yok', black < 40, 'siyah piksel=$black');
  checks.check(
    emoji ? '$label: emoji çizildi' : '$label: baş harfler çizildi',
    mark > (emoji ? 150 : 80),
    'piksel=$mark',
  );
}

/// Bir test bölümünü çalıştırır. Beklenmeyen bir hata (ör. düğme bulunamadı)
/// kaydedilir ve sonraki bölümler yine denenir: tek bir sorun raporun geri
/// kalanını kaybettirmesin. Her bölümden sonra ana harita ekranına dönülür.
Future<void> section(
  WidgetTester t,
  Checks checks,
  String name,
  Future<void> Function() body,
) async {
  try {
    await body();
  } catch (e, st) {
    checks.check('$name: beklenmeyen hata', false, '$e'.split('\n').first);
    debugPrint('E2E_ERROR: $name: $e\n$st');
    debugPrint('E2E_INFO: ekran durumu: ${screenState(t)}');
    final slug = name.replaceAll(RegExp(r'[^A-Za-z0-9]+'), '_');
    debugPrint('E2E_CHECKPOINT:err_$slug');
    await pumpFor(t, const Duration(milliseconds: 1500));
  }
  try {
    t
        .state<NavigatorState>(find.byType(Navigator).first)
        .popUntil((r) => r.isFirst);
    await pumpFor(t, const Duration(milliseconds: 900));
  } catch (_) {}
}

/// Bir ekran geri gider; ana ekranı (ilk rota) asla kapatmaz. Önceden açılmamış
/// bir ekran için çağrılınca haritayı kapatıp sonraki tüm adımları bozuyordu.
Future<void> back(WidgetTester t) async {
  final nav = t.state<NavigatorState>(find.byType(Navigator).first);
  if (nav.canPop()) {
    nav.pop();
  } else {
    debugPrint('E2E_WARN: back() ana ekranda çağrıldı, yok sayıldı');
  }
  await pumpFor(t, const Duration(milliseconds: 900));
}

/// Hata ayıklama için: şu an hangi ana ekranlar ağaçta.
String screenState(WidgetTester t) {
  final types = <String, Finder>{
    'Home': find.byType(HomeMapScreen, skipOffstage: false),
    'HomeOnstage': find.byType(HomeMapScreen),
    'FriendSheet': find.byType(FriendSheet),
    'Friends': find.byType(FriendsScreen),
    'Meetups': find.byType(MeetupsScreen),
    'MeetupDetail': find.byType(MeetupDetailScreen),
    'Navigation': find.byType(NavigationScreen),
    'Settings': find.byType(SettingsScreen),
    'BottomSheet': find.byType(BottomSheet),
  };
  return types.entries
      .where((e) => e.value.evaluate().isNotEmpty)
      .map((e) => e.key)
      .join(',');
}

/// Yerel harita görünümüne (Android'de MapLibre'nin kendi View'ı) dokunuş için
/// gerçekçi zaman damgası. flutter_test'in sentetik dokunuşları zaman damgası 0
/// ile gelir; Android'in GestureDetector'ı uzun basma zamanlayıcısını dokunuşun
/// downTime'ına göre kurduğu için 0 zamanlı her dokunuş anında "uzun basma"
/// sayılıyordu (avatara dokununca buluşma oluşturma açılıyordu). Gerçek
/// parmakla dokunuşlarda zaman damgası doğru olduğundan uygulamayı etkilemez.
Duration nativeStamp() {
  final frame = SchedulerBinding.instance.currentSystemFrameTimeStamp;
  final timeline = Duration(microseconds: Timeline.now);
  return frame > timeline ? frame : timeline;
}

Future<void> nativeTap(WidgetTester t, Offset at) async {
  final ts = nativeStamp();
  debugPrint(
    'E2E_INFO: nativeTap at $at ts=${ts.inMilliseconds}ms '
    '(frame=${SchedulerBinding.instance.currentSystemFrameTimeStamp.inMilliseconds} '
    'timeline=${Timeline.now ~/ 1000})',
  );
  final g = await t.createGesture();
  await g.down(at, timeStamp: ts);
  await g.up(timeStamp: ts + const Duration(milliseconds: 60));
}

Future<void> nativeLongPress(WidgetTester t, Offset at) async {
  final ts = nativeStamp();
  final g = await t.createGesture();
  await g.down(at, timeStamp: ts);
  await pumpFor(t, const Duration(milliseconds: 1500));
  await g.up(timeStamp: ts + const Duration(milliseconds: 1500));
}

/// Android'de CI betiğine gerçek bir dokunuş yaptırır (`adb shell input`):
/// parmakla aynı giriş yolu (sistem → FlutterView → harita). [kind]: `tap`
/// veya `longpress`. [done] doğru olana kadar bekler; iOS'ta false döner.
Future<bool> adbGesture(
  WidgetTester t,
  String kind,
  Offset at,
  bool Function() done, {
  Duration timeout = const Duration(seconds: 8),
}) async {
  if (!Platform.isAndroid) return false;
  final binding = IntegrationTestWidgetsFlutterBinding.instance;
  binding.shouldPropagateDevicePointerEvents = true;
  try {
    final dpr = t.view.devicePixelRatio;
    debugPrint(
      'E2E_ACTION:$kind:${(at.dx * dpr).round()}:${(at.dy * dpr).round()}',
    );
    return await waitUntil(t, done, timeout: timeout);
  } finally {
    binding.shouldPropagateDevicePointerEvents = false;
  }
}

/// [f] ekranın içinde tamamen görünene kadar bekler (alt sayfa açılırken
/// düğmeler önce ekranın altındadır; o sırada dokunuş boşa gider, CI #36).
Future<bool> onScreen(WidgetTester t, Finder f, {Duration timeout = const Duration(seconds: 6)}) =>
    waitUntil(
      t,
      () {
        if (f.evaluate().isEmpty) return false;
        final r = t.getRect(f);
        final s = t.view.physicalSize / t.view.devicePixelRatio;
        return r.top >= 0 && r.bottom <= s.height;
      },
      timeout: timeout,
    );

/// Açık alt sayfaları/ekranları kapatıp haritaya döner.
/// Alt çubuktaki Ayarlar sekmesine dokun. Yalnız dokunulabilir olanı seç:
/// arka plandan dönünce ağaçta aynı yazının görünmeyen bir kopyası da
/// kalabiliyordu ve ilki ona denk geliyordu (API 36, CI #49).
Future<void> tapSettingsTab(WidgetTester t) async {
  Finder target() {
    for (final label in ['Ayarlar', 'Settings']) {
      final f = find.text(label).hitTestable();
      if (f.evaluate().isNotEmpty) return f.first;
    }
    return find.text('Ayarlar').evaluate().isNotEmpty
        ? find.text('Ayarlar').first
        : find.text('Settings').first;
  }

  await waitUntil(
    t,
    () =>
        find.text('Ayarlar').hitTestable().evaluate().isNotEmpty ||
        find.text('Settings').hitTestable().evaluate().isNotEmpty,
    timeout: const Duration(seconds: 5),
  );
  await t.tap(target());
}

Future<void> toHome(WidgetTester t) async {
  t
      .state<NavigatorState>(find.byType(Navigator).first)
      .popUntil((r) => r.isFirst);
  await pumpFor(t, const Duration(milliseconds: 900));
}

void main() {
  IntegrationTestWidgetsFlutterBinding.ensureInitialized();

  testWidgets(
    'Arkada uçtan uca: giriş → harita → 3B → yol tarifi → buluşma → hayalet → dil',
    (tester) async {
      final checks = Checks();
      final gps = FakeLocationSource(_start);
      await app.runArkada(
        overrides: [
          locationSourceProvider.overrideWithValue(gps),
          // Sistem bildirim izni diyaloğu testi kapatmasın.
          notificationPermissionProvider.overrideWithValue(() async => true),
        ],
      );

      // ------------------------------------------------- karşılama (D85)
      // Temiz kurulumda girişten önce 4 sayfa; uygulama verisi kaldıysa yok.
      final demoChip = find.byKey(const Key('demo-u_demo'));
      final intro = find.byType(IntroScreen);
      await waitUntil(
        tester,
        () => demoChip.evaluate().isNotEmpty || intro.evaluate().isNotEmpty,
        timeout: const Duration(seconds: 60),
      );
      if (intro.evaluate().isNotEmpty) {
        // Release duman testi "Atla"ya adb ile dokunur.
        reportCoord(tester, 'intro_skip', find.byKey(const Key('intro-skip')));
        await checkpoint(tester, '00_intro');
        // Sayfa kayması yavaş bir simülatörde 900 ms'yi aşabiliyor: son
        // dokunuş kayma bitmeden gelince "Başlayalım" yerine yine "İleri"
        // sayılıyordu (iOS, CI #47). Karşılama kapanana kadar, en çok iki
        // tur dokunulur.
        for (var i = 0;
            i < IntroScreen.pageCount * 2 && intro.evaluate().isNotEmpty;
            i++) {
          await tester.tap(find.byKey(const Key('intro-next')));
          await pumpFor(tester, const Duration(milliseconds: 900));
        }
        checks.check(
          'ilk açılış: 4 karşılama sayfası → "Başlayalım" → giriş ekranı',
          intro.evaluate().isEmpty,
        );
      }

      // ---------------------------------------------------------------- giriş
      checks.check(
        'giriş ekranı açıldı',
        await waitUntil(
          tester,
          () => demoChip.evaluate().isNotEmpty,
          timeout: const Duration(seconds: 60),
        ),
      );
      checks.check(
        'başlatma hatası yok',
        find.textContaining('Startup failed').evaluate().isEmpty,
      );
      await checkpoint(tester, '01_login');
      reportCoord(tester, 'demo', demoChip);

      // ------------------------------------------- şifresiz giriş (D47)
      // E-postaya bağlantı → (demo/emulator gelen kutusu) bağlantıyı aç →
      // yeni hesap → açık rıza → reddet = çıkış → giriş ekranına dönüş.
      // Firebase emulator kolunda gerçek Firebase Auth e-posta bağlantısı akışı.
      final linkEmail = 'e2e-${DateTime.now().millisecondsSinceEpoch}@arkada.test';
      await tester.enterText(find.byKey(const Key('login-id')), linkEmail);
      await tester.tap(find.byKey(const Key('login-continue')));
      checks.check(
        'şifresiz giriş: e-postaya giriş bağlantısı gönderildi',
        await waitUntil(
          tester,
          () => find.byKey(const Key('link-sent')).evaluate().isNotEmpty,
          timeout: const Duration(seconds: 30),
        ),
        find.byKey(const Key('login-error')).evaluate().isEmpty
            ? ''
            : (tester.widget<Text>(find.descendant(
                of: find.byKey(const Key('login-error')),
                matching: find.byType(Text),
              )).data ?? ''),
      );
      await checkpoint(tester, '01a_link_sent');
      final inbox = find.byKey(const Key('demo-inbox'));
      if (inbox.evaluate().isNotEmpty) {
        await tester.ensureVisible(inbox);
        await tester.tap(inbox);
        await pumpFor(tester, const Duration(seconds: 1));
      }
      checks.check(
        'şifresiz giriş: bağlantıyla yeni hesap açıldı → önce açık rıza',
        await waitUntil(
          tester,
          () => find.byType(ConsentScreen).evaluate().isNotEmpty,
          timeout: const Duration(seconds: 30),
        ),
      );
      final decline = find.byKey(const Key('consent-decline'));
      if (decline.evaluate().isNotEmpty) {
        await tester.ensureVisible(decline);
        await tester.tap(decline);
        await pumpFor(tester, const Duration(seconds: 1));
      }
      checks.check(
        'rızayı reddetmek oturumu kapatır → giriş ekranı',
        await waitUntil(
          tester,
          () => demoChip.evaluate().isNotEmpty,
          timeout: const Duration(seconds: 30),
        ),
      );

      await tester.scrollUntilVisible(
        demoChip,
        200,
        scrollable: find.byType(Scrollable).first,
      );
      await tester.tap(demoChip);
      await pumpFor(tester, const Duration(seconds: 1));

      final homeFinder = find.byType(HomeMapScreen);
      // ------------------------------------------------- açık rıza (D42)
      final consentFinder = find.byType(ConsentScreen);
      await waitUntil(
        tester,
        () => homeFinder.evaluate().isNotEmpty || consentFinder.evaluate().isNotEmpty,
      );
      if (consentFinder.evaluate().isNotEmpty) {
        final go = find.byKey(const Key('consent-continue'));
        checks.check(
          'rıza ekranı: kutular işaretlenmeden devam edilemez',
          tester.widget<FilledButton>(go).onPressed == null,
        );
        // Release duman testi aynı yerlere adb ile dokunur.
        reportCoord(tester, 'consent_age', find.byKey(const Key('consent-age')));
        reportCoord(tester, 'consent_accept', find.byKey(const Key('consent-accept')));
        reportCoord(tester, 'consent_terms', find.byKey(const Key('consent-terms')));
        reportCoord(tester, 'consent_continue', go);
        await checkpoint(tester, '01b_consent');
        await tester.tap(find.byKey(const Key('consent-age')));
        await tester.tap(find.byKey(const Key('consent-accept')));
        await tester.tap(find.byKey(const Key('consent-terms')));
        await pumpFor(tester, const Duration(milliseconds: 500));
        await tester.tap(go);
        await pumpFor(tester, const Duration(seconds: 1));
      }
      checks.check(
        'demo hesabıyla giriş → harita ekranı',
        await waitUntil(tester, () => homeFinder.evaluate().isNotEmpty),
      );
      final home = tester.state<HomeMapScreenState>(homeFinder);
      final container = ProviderScope.containerOf(tester.element(homeFinder));
      final Backend backend = container.read(backendProvider);

      // ------------------------------------------------------ harita çizildi mi
      checks.check(
        'harita stili yüklendi (MapLibre)',
        await waitUntil(
          tester,
          () => home.debugLayers?.ready == true,
          timeout: const Duration(seconds: 90),
        ),
      );
      final c = home.debugController!;
      var counts = <String, int>{};
      final tilesOk = await waitUntil(
        tester,
        () async {
          counts = await layerCounts(tester, c);
          final roads = sumWhere(counts, (k) => k.startsWith('road'));
          final buildings = counts[MapStyleBuilder.building2dLayer] ?? 0;
          return roads > 0 && buildings > 0;
        },
        timeout: const Duration(seconds: 90),
        step: const Duration(seconds: 2),
      );
      checks.check(
        'OpenFreeMap vektör karoları çizildi (yol + bina)',
        tilesOk,
        'roads=${sumWhere(counts, (k) => k.startsWith('road'))} '
            'buildings=${counts[MapStyleBuilder.building2dLayer]}',
      );
      int areasIn(Map<String, int> m) => sumWhere(
        m,
        (k) =>
            k.startsWith('landuse') ||
            k.startsWith('landcover') ||
            k == 'park' ||
            k == 'water',
      );
      int labelsIn(Map<String, int> m) => sumWhere(
        m,
        (k) => k.endsWith('label') || k == 'poi' || k == 'water-name',
      );
      var areas = areasIn(counts);
      var labels = labelsIn(counts);
      if (areas == 0 || labels == 0) {
        // Yollar sorgulanabilir olduğunda alanlar/yazılar bazen bir an sonra
        // gelir (ekranda çizili oldukları halde ilk sorgu 0 dönebiliyor).
        await waitUntil(
          tester,
          () async {
            counts = await layerCounts(tester, c);
            areas = areasIn(counts);
            labels = labelsIn(counts);
            return areas > 0 && labels > 0;
          },
          timeout: const Duration(seconds: 30),
          step: const Duration(seconds: 2),
        );
      }
      checks.check(
        'alan katmanları (su/park/yerleşim) çizildi',
        areas > 0,
        'areas=$areas',
      );
      checks.check('yazılar (glyph) çizildi', labels > 0, 'labels=$labels');

      var people = 0;
      checks.check(
        'arkadaş avatarları haritada',
        await waitUntil(tester, () async {
          people = await count(tester, c, [MapLayers.peopleLayer]);
          return people >= 3;
        }, timeout: const Duration(seconds: 30)),
        'people=$people',
      );
      // Arkadaşların göründüğü kamera. Yer arama ve navigasyon kamerayı başka
      // yere götürür; arka plandan dönüş denetimi buraya dönüp avatar sayar.
      final friendsView = c.cameraPosition;
      checks.check(
        'benim konumum yayınlandı (Firestore)',
        await waitUntil(
          tester,
          () async => (await backend.db.doc('locations/u_demo').get()).exists,
          timeout: const Duration(seconds: 15),
        ),
      );
      await checkpoint(tester, '02_map_normal');

      await section(tester, checks, 'avatar görseli', () async {
        // ------------------------------------------ avatar PNG'si (cihazda çizilen)
        const flower = AppUser(
          uid: 'u_e2e_avatar',
          displayName: 'Test Kişi',
          emoji: '🌸',
          colorValue: 0xFFA8DADC,
        );
        const initials = AppUser(
          uid: 'u_e2e_initials',
          displayName: 'Test Kişi',
          colorValue: 0xFFFFB5A7,
        );
        final a = await AvatarRenderer.render(flower);
        dumpPng('avatar_emoji', a);
        inspectAvatar(
          checks,
          'avatar (emoji)',
          a,
          const Color(0xFFA8DADC),
          emoji: true,
        );
        final b = await AvatarRenderer.render(initials, highlight: false);
        dumpPng('avatar_initials', b);
        inspectAvatar(
          checks,
          'avatar (baş harf)',
          b,
          const Color(0xFFFFB5A7),
          emoji: false,
        );
        final me = await AvatarRenderer.render(flower, highlight: true);
        dumpPng('avatar_me', me);
        final ring = decodePng(me).at(64 - 53, 60);
        checks.check(
          'avatar (ben): pembe kenarlık',
          ring[3] > 235 && _diff(ring, const Color(0xFFFF8FAB)) < 40,
          _rgba(ring),
        );
        final stale = await AvatarRenderer.render(flower, faded: true);
        dumpPng('avatar_faded', stale);
        // Durum rozeti (D53): sağ üstte beyaz daire, ortasında emoji.
        final badged = await AvatarRenderer.render(flower, badge: '📖');
        dumpPng('avatar_badge', badged);
        final bimg = decodePng(badged);
        const bc = AvatarRenderer.badgeCenter;
        final bRing = bimg.at(bc.dx - 24, bc.dy);
        var bGlyph = false;
        for (var dx = -8; dx <= 8 && !bGlyph; dx += 2) {
          for (var dy = -8; dy <= 8 && !bGlyph; dy += 2) {
            final px = bimg.at(bc.dx + dx, bc.dy + dy);
            bGlyph = px[3] > 200 && (px[0] < 200 || px[1] < 200 || px[2] < 200);
          }
        }
        checks.check(
          'avatar: durum rozeti (beyaz daire + emoji)',
          bRing[3] > 235 && bRing[0] > 235 && bRing[1] > 235 && bRing[2] > 235 && bGlyph,
          'kenar=${_rgba(bRing)} emoji=$bGlyph',
        );
        final pin = await AvatarRenderer.renderMeetupPin();
        dumpPng('meetup_pin', pin);
        final pimg = decodePng(pin);
        final pink = pimg.at(64 - 34, 52);
        final white = pimg.at(64 - 24, 52);
        checks.check(
          'buluşma iğnesi: pembe damla + beyaz daire',
          pink[3] > 235 &&
              _diff(pink, const Color(0xFFFF8FAB)) < 40 &&
              white[3] > 235 &&
              white[0] > 235 &&
              white[1] > 235 &&
              white[2] > 235,
          'pembe=${_rgba(pink)} beyaz=${_rgba(white)}',
        );
        // D91: koyu çerçeve ve daire-üçgen birleşiminde boşluk olmaması
        // (Android'de yerel çizim, iOS'ta Dart çizimi denetlenir).
        final edge = pimg.at(24, 52);
        final joint = pimg.at(64, 86);
        checks.check(
          'buluşma iğnesi: koyu çerçeve + boşluksuz damla',
          edge[3] > 200 &&
              _diff(edge, AvatarRenderer.meetupPinOutline) < 60 &&
              joint[3] > 235 &&
              _diff(joint, AvatarRenderer.meetupPinBody) < 40,
          'çerçeve=${_rgba(edge)} birleşim=${_rgba(joint)}',
        );
        // Bilgi için: aynı avatarın Flutter GPU (Picture.toImage) ile çizimi.
        // Bazı GPU'larda bozuk çıktığı için uygulama Android'de yerel çizimi
        // kullanıyor; burada yalnızca karşılaştırma görseli olarak kaydedilir.
        try {
          final g = await AvatarRenderer.renderInDart(
            flower,
          ).timeout(const Duration(seconds: 10));
          dumpPng('avatar_gpu_reference', g);
        } catch (e) {
          debugPrint('E2E_WARN: GPU avatar reference failed: $e');
        }
      });

      await section(tester, checks, 'canlı hareket', () async {
        // ------------------------------------------------- canlı hareket (botlar)
        // Botlar birkaç saniyede bir konum yazar; yavaş emülatörde (Firebase
        // emulator modunda) güncellemenin haritaya ulaşması gecikebilir, bu
        // yüzden 25 sn'ye kadar herhangi bir hareketi bekle.
        final before = await peoplePositions(tester, c);
        var moved = <String>[];
        await waitUntil(
          tester,
          () async {
            final after = await peoplePositions(tester, c);
            moved = [
              for (final e in after.entries)
                if (before[e.key] != null &&
                    (before[e.key]![0] != e.value[0] ||
                        before[e.key]![1] != e.value[1]))
                  e.key,
            ];
            return moved.isNotEmpty;
          },
          timeout: const Duration(seconds: 25),
          step: const Duration(seconds: 1),
        );
        checks.check(
          'arkadaşlar canlı hareket ediyor',
          moved.isNotEmpty,
          'moved=$moved',
        );
      });

      await section(tester, checks, '2B/3B modları', () async {
        // ------------------------------------------------------- yürüyüş = 3B
        reportCoord(tester, 'walking', find.text('Walking'));
        reportCoord(tester, 'driving', find.text('Driving'));
        await tester.tap(find.text('Walking'));
        await pumpFor(tester, const Duration(seconds: 3));
        // (getLayerVisibility Android'de yok: ekranda ne çizildiğine bakıyoruz.)
        var b3d = 0;
        checks.check(
          'yürüyüş modunda 3B binalar (fill-extrusion) çizildi',
          await waitUntil(
            tester,
            () async {
              b3d = await count(tester, c, [MapStyleBuilder.building3dLayer]);
              return b3d > 0;
            },
            timeout: const Duration(seconds: 45),
            step: const Duration(seconds: 2),
          ),
          'buildings3d=$b3d',
        );
        checks.check(
          'yürüyüş modunda kamera eğik',
          (c.cameraPosition?.tilt ?? 0) > 30,
          'tilt=${c.cameraPosition?.tilt}',
        );
        await checkpoint(tester, '03_walking_3d');
        // GHSL yükseklikleri (D54): Levent'te (hücre ortalaması ≈ 40 m) bilgisi
        // olmayan binalar yükseltilmiş olmalı. Kadıköy'ün ortalaması 12 m ile
        // aynı, orada yükseltilecek bina çıkmayabilir: kamera Levent'e gider.
        final idx = HeightGridIndex.parse(
          await rootBundle.loadString('assets/heights/index.json'),
        );
        const levent = GeoPoint(41.0790, 29.0110);
        if (idx.cityFor(levent) != null) {
          final before = c.cameraPosition;
          await c.moveCamera(CameraUpdate.newCameraPosition(CameraPosition(
            target: toLatLng(levent),
            zoom: 16.3,
            tilt: 60,
            bearing: 20,
          )));
          var tall = 0;
          checks.check(
            'yürüyüş modunda GHSL ile yükseltilen binalar çizildi (Levent)',
            await waitUntil(
              tester,
              () async {
                await home.refreshBuildingHeights();
                tall = await count(tester, c, [MapStyleBuilder.buildingGhslLayer]);
                return home.debugTallerBuildings > 0 && tall > 0;
              },
              timeout: const Duration(seconds: 45),
              step: const Duration(seconds: 3),
            ),
            'yükseltilen=${home.debugTallerBuildings} çizilen=$tall',
          );
          await checkpoint(tester, '03b_walking_ghsl_levent');
          if (before != null) {
            await c.moveCamera(CameraUpdate.newCameraPosition(before));
            await pumpFor(tester, const Duration(seconds: 2));
          }
        } else {
          debugPrint('E2E_INFO: GHSL ızgarası yok, yükseltme denetimi atlandı');
        }

        // ------------------------------------------------------ araç = 2B
        await tester.tap(find.text('Driving'));
        await pumpFor(tester, const Duration(seconds: 3));
        var b3dDriving = -1;
        var b2d = 0;
        checks.check(
          'araç modunda 2B (3B bina yok, düz kamera, düz binalar çizili)',
          await waitUntil(
            tester,
            () async {
              b3dDriving = await count(tester, c, [
                MapStyleBuilder.building3dLayer,
              ]);
              b2d = await count(tester, c, [MapStyleBuilder.building2dLayer]);
              return b3dDriving == 0 &&
                  b2d > 0 &&
                  (c.cameraPosition?.tilt ?? 99) < 1;
            },
            timeout: const Duration(seconds: 20),
            step: const Duration(seconds: 1),
          ),
          'buildings3d=$b3dDriving buildings2d=$b2d tilt=${c.cameraPosition?.tilt}',
        );
        await checkpoint(tester, '04_driving_2d');
      });

      await section(tester, checks, 'avatar + yanına git', () async {
        // ----------------------------------- haritada avatara dokun → kişi kartı
        // Demo botları dolaşıyor: Ayşe o an başka biriyle tek avatarda
        // toplanmışsa (D123) dokunuş kümeyi açardı. Kamera onu ayıracak kadar
        // yaklaşır, kümeler kamera durunca yeniden hesaplanır.
        bool ayseClustered() =>
            home.debugLayers?.debugClusters.values.any((m) => m.contains('u_ayse')) ?? false;
        if (ayseClustered()) {
          final at = home.debugLayers?.debugShownPeople['u_ayse'];
          if (at != null) {
            await c.moveCamera(CameraUpdate.newLatLngZoom(LatLng(at.lat, at.lng), 17.5));
            final ok = await waitUntil(
              tester,
              () => !ayseClustered(),
              timeout: const Duration(seconds: 10),
            );
            debugPrint('E2E_INFO: Ayşe kümedeydi, kamera yaklaştı (ayrıldı=$ok)');
          }
        }
        final positions = await peoplePositions(tester, c);
        final ayse = positions['u_ayse'];
        var sheetOpened = false;
        var how = 'yok';
        if (ayse != null) {
          final p = await c.toScreenLocation(LatLng(ayse[1], ayse[0]));
          final k = mapUnitsPerLogicalPixel(tester);
          // Avatar noktanın üstünde (anchor: bottom) çizilir.
          final at = Offset(p.x / k, p.y / k - 18);
          bool friendSheet() => find.byType(FriendSheet).evaluate().isNotEmpty;
          // 1) Parmakla aynı yol: CI betiği `adb shell input tap` gönderir.
          sheetOpened = await adbGesture(tester, 'tap', at, friendSheet);
          if (sheetOpened) how = 'gerçek dokunuş (adb)';
          if (!sheetOpened) {
            debugPrint(
              'E2E_INFO: gerçek dokunuş sonrası: ${screenState(tester)}',
            );
            await toHome(tester);
            // 2) Test sürücüsünün dokunuşu (zaman damgası düzeltilmiş).
            await nativeTap(tester, at);
            sheetOpened = await waitUntil(
              tester,
              () => find.byType(FriendSheet).evaluate().isNotEmpty,
              timeout: const Duration(seconds: 6),
            );
            if (sheetOpened) how = 'test dokunuşu';
          }
        }
        if (Platform.isAndroid) {
          checks.check(
            'haritada avatara dokununca kişi kartı açılıyor',
            sheetOpened,
            'ayse=${ayse != null}, $how',
          );
          checks.check(
            'avatara GERÇEK dokunuş (adb shell input tap) kişi kartını açtı',
            how == 'gerçek dokunuş (adb)',
          );
        } else if (!sheetOpened) {
          // iOS: test sürücüsünün dokunuşu yerel haritaya (UIKit) ulaşmıyor;
          // kart aşağıda arkadaş listesinden açılır.
          debugPrint(
            'E2E_INFO: iOS: haritaya dokunuş test sürücüsünden yapılamıyor, '
            'kişi kartı listeden açılıyor (ayse=${ayse != null})',
          );
        }
        if (!sheetOpened) {
          debugPrint(
            'E2E_INFO: avatar dokunuşu sonrası: ${screenState(tester)}',
          );
          // Yedek yol: arkadaş listesinden aç.
          await toHome(tester);
          await tester.tap(find.text('Friends'));
          await waitUntil(
            tester,
            () => find.byType(FriendsScreen).evaluate().isNotEmpty,
            timeout: const Duration(seconds: 5),
          );
          await tester.tap(find.text('Ayşe Yılmaz').last);
          await waitUntil(
            tester,
            () => find.byType(FriendSheet).evaluate().isNotEmpty,
            timeout: const Duration(seconds: 5),
          );
        }
        checks.check(
          'kişi kartında arkadaşın durumu görünüyor (☕ Ayşe)',
          await waitUntil(
            tester,
            () => find
                .byKey(const Key('status-line-u_ayse'))
                .evaluate()
                .isNotEmpty,
            timeout: const Duration(seconds: 8),
          ),
        );
        await checkpoint(tester, '05_friend_sheet');

        // ------------------------------------------------- hızlı tepki (D109)
        // Firebase kolunda gerçek kurallarla: yalnız arkadaşa, listedeki emoji.
        final poke = find.byKey(const Key('poke-0'));
        if (poke.evaluate().isNotEmpty) {
          await tester.ensureVisible(poke);
          await pumpFor(tester, const Duration(milliseconds: 300));
          await tester.tap(poke);
        }
        final pokeNote = find.byKey(const Key('poke-note'));
        final pokeSent = await waitUntil(
          tester,
          () => find.textContaining('👋 sent ✓').evaluate().isNotEmpty,
          timeout: const Duration(seconds: 10),
        );
        checks.check(
          'kişi kartından hızlı tepki gönderildi (👋)',
          pokeSent,
          pokeNote.evaluate().isEmpty
              ? 'not yok'
              : tester.widget<Text>(pokeNote).data ?? '',
        );

        // ------------------------------------------------- yanına git (navigasyon)
        await tester.ensureVisible(find.byKey(const Key('go-to-friend')));
        await pumpFor(tester, const Duration(milliseconds: 300));
        await tester.tap(find.byKey(const Key('go-to-friend')));
        await pumpFor(tester, const Duration(seconds: 1));
        final navFinder = find.byType(NavigationScreen);
        checks.check(
          '“Yanına git” navigasyon ekranını açtı',
          await waitUntil(tester, () => navFinder.evaluate().isNotEmpty),
        );
        if (navFinder.evaluate().isNotEmpty) {
          final nav = tester.state<NavigationScreenState>(navFinder);
          checks.check(
            'navigasyon: rota + kalan mesafe hesaplandı',
            await waitUntil(
              tester,
              () =>
                  nav.debugLayers?.ready == true &&
                  nav.debugSnapshot.remainingM != null,
              timeout: const Duration(seconds: 60),
            ),
            'remaining=${nav.debugSnapshot.remainingM?.round()} m',
          );
          final nc = nav.debugController;
          var route = 0;
          if (nc != null) {
            await waitUntil(tester, () async {
              route = await count(tester, nc, [MapLayers.routeLayer]);
              return route > 0;
            }, timeout: const Duration(seconds: 30));
          }
          checks.check(
            'navigasyon: rota çizgisi haritada',
            route > 0,
            'route=$route',
          );
          checks.check(
            'navigasyon: kalan mesafe ve varış saati gösteriliyor',
            find.text('Remaining').evaluate().isNotEmpty &&
                find.text('ETA').evaluate().isNotEmpty,
          );
          await checkpoint(tester, '06_navigation');

          final d0 = nav.debugSnapshot.remainingM ?? 0;
          final target = nav.debugSnapshot.target;
          if (target != null) {
            // Hedefe doğru yürü: kalan mesafe azalmalı.
            gps.moveTo(
              GeoPoint(
                _start.lat + (target.lat - _start.lat) * 0.6,
                _start.lng + (target.lng - _start.lng) * 0.6,
              ),
            );
          }
          checks.check(
            'navigasyon: yürüdükçe kalan mesafe azalıyor',
            await waitUntil(
              tester,
              () => (nav.debugSnapshot.remainingM ?? d0) < d0 * 0.75,
              timeout: const Duration(seconds: 30),
            ),
            'önce=${d0.round()} m, sonra=${nav.debugSnapshot.remainingM?.round()} m',
          );
          await checkpoint(tester, '07_navigation_progress');
          await back(tester);
          gps.moveTo(_start);
          await pumpFor(tester, const Duration(seconds: 2));
        }
      });

      await section(tester, checks, 'buluşma daveti', () async {
        // ---------------------------------------------------- buluşma daveti
        await tester.tap(find.text('Meetups'));
        checks.check(
          '“Buluşmalar” yazısına dokununca ekran açılıyor',
          await waitUntil(
            tester,
            () => find.byType(MeetupsScreen).evaluate().isNotEmpty,
            timeout: const Duration(seconds: 5),
          ),
        );
        await waitUntil(
          tester,
          () => find.text('Kahve ☕').evaluate().isNotEmpty,
          timeout: const Duration(seconds: 10),
        );
        checks.check(
          'buluşma daveti listede',
          find.text('Kahve ☕').evaluate().isNotEmpty,
        );
        await checkpoint(tester, '08_meetups');
        if (await tapIfPresent(tester, find.text('Kahve ☕'))) {
          await waitUntil(
            tester,
            () => find.byType(MeetupDetailScreen).evaluate().isNotEmpty,
          );
          await tapIfPresent(tester, find.byKey(const Key('accept-meetup')));
          checks.check(
            'buluşma kabul edildi → yol tarifi düğmesi',
            await waitUntil(
              tester,
              () => find
                  .byKey(const Key('meetup-directions'))
                  .evaluate()
                  .isNotEmpty,
            ),
          );
          await checkpoint(tester, '09_meetup_detail');
          // Buluşma sohbeti (D122): kabul eden davetli yazabilir; Firebase
          // kolunda gerçek kurallardan geçmeli.
          final chat = find.byKey(const Key('meetup-chat'));
          if (chat.evaluate().isNotEmpty) {
            await tester.ensureVisible(chat);
            await pumpFor(tester, const Duration(milliseconds: 300));
            await tester.tap(chat);
            if (await waitUntil(
              tester,
              () => find.byKey(const Key('chat-input')).evaluate().isNotEmpty,
              timeout: const Duration(seconds: 8),
            )) {
              const text = 'E2E buluşma ✋';
              await tester.enterText(find.byKey(const Key('chat-input')), text);
              await tester.tap(find.byKey(const Key('chat-send')));
              checks.check(
                'buluşma sohbetine mesaj gönderildi',
                await waitUntil(
                  tester,
                  () async => (await backend.db
                          .collection('meetups/m_kahve/messages')
                          .where('from', isEqualTo: 'u_demo')
                          .get(const GetOptions(source: Source.server)))
                      .docs
                      .any((d) => d.data()['text'] == text),
                  timeout: const Duration(seconds: 15),
                ),
              );
              await back(tester);
            } else {
              checks.check('buluşma sohbeti açıldı', false, screenState(tester));
            }
          } else {
            checks.check('buluşma ekranında Sohbet düğmesi', false);
          }
          await back(tester);
        }
        await back(tester);
        var pins = 0;
        checks.check(
          'kabul edilen buluşma haritada iğne olarak görünüyor',
          await waitUntil(tester, () async {
            pins = await count(tester, c, [MapLayers.meetupLayer]);
            return pins >= 1;
          }, timeout: const Duration(seconds: 20)),
          'pins=$pins',
        );
      });

      await section(tester, checks, 'buluşma oluşturma', () async {
        // ----------------------------- uzun bas → yeni buluşma noktası oluştur
        var pins = 0;
        final mapCenter = tester.getCenter(find.byType(MapLibreMap).first);
        final titleField = find.byKey(const Key('meetup-title'));
        bool titleShown() => titleField.evaluate().isNotEmpty;
        // Uzun basılacak yer boş olsun: avatarın/iğnenin üstüne uzun basmak
        // artık onu açıyor (buluşma oluşturmuyor). Yeni iğnenin çizileceği
        // alan (noktanın hemen üstü) da boş olsun ki CI onu ekran görüntüsünde
        // piksel olarak arayabilsin (announcePin). Botlar dolaştığı için
        // birkaç aday noktadan haritada boş olanı seç.
        final k = mapUnitsPerLogicalPixel(tester);
        final dpr = tester.view.devicePixelRatio;
        Future<bool> pointFree(Offset p) async {
          final hit = await home.debugLayers?.hitTest(
            math.Point(p.dx * k, p.dy * k),
          );
          return hit != null && hit.uid == null && hit.meetupId == null;
        }

        Future<bool> areaFree(Offset p) async {
          if (!await pointFree(p)) return false;
          final m = k / dpr; // fiziksel piksel → harita birimi
          final x = p.dx * dpr, y = p.dy * dpr;
          try {
            final f = await c.queryRenderedFeaturesInRect(
              Rect.fromLTRB(
                (x - 60) * m,
                (y - 115) * m,
                (x + 60) * m,
                (y + 15) * m,
              ),
              [MapLayers.peopleLayer, MapLayers.meetupLayer],
              null,
            );
            return f.isEmpty;
          } catch (_) {
            return false;
          }
        }

        const candidates = [
          Offset(0, 90),
          Offset(0, 160),
          Offset(-100, 130),
          Offset(100, 130),
          Offset(0, 230),
          Offset(-120, 220),
          Offset(120, 220),
        ];
        var at = mapCenter + candidates.first;
        var chosen = false;
        for (final strict in const [true, false]) {
          for (final o in candidates) {
            final p = mapCenter + o;
            if (strict ? await areaFree(p) : await pointFree(p)) {
              at = p;
              chosen = true;
              if (!strict) {
                debugPrint('E2E_INFO: iğnenin yeri tam boş değil: $o');
              }
              break;
            }
          }
          if (chosen) break;
        }
        var sheetOk = await adbGesture(tester, 'longpress', at, titleShown);
        var how = 'gerçek uzun basma (adb)';
        if (!sheetOk) {
          debugPrint(
            'E2E_INFO: gerçek uzun basma sonrası: ${screenState(tester)}',
          );
          await toHome(tester);
          await nativeLongPress(tester, at);
          sheetOk = await waitUntil(
            tester,
            titleShown,
            timeout: const Duration(seconds: 6),
          );
          how = 'test dokunuşu';
        }
        if (!sheetOk && !Platform.isAndroid) {
          // iOS: test sürücüsünün dokunuşu yerel haritaya ulaşmıyor; uzun
          // basmanın yaptığını ekranın kendi işleyicisiyle yap ki buluşma
          // oluşturma akışının geri kalanı yine sınansın.
          await toHome(tester);
          final point = math.Point(at.dx * k, at.dy * k);
          unawaited(home.debugLongPress(point, await c.toLatLng(point)));
          sheetOk = await waitUntil(
            tester,
            titleShown,
            timeout: const Duration(seconds: 6),
          );
          how = 'iOS: uzun basma işleyicisi doğrudan';
        }
        if (Platform.isAndroid) {
          checks.check(
            'haritaya uzun basınca buluşma oluşturma açılıyor',
            sheetOk,
            sheetOk ? how : '',
          );
          checks.check(
            'haritaya GERÇEK uzun basma (adb) buluşma oluşturmayı açtı',
            sheetOk && how == 'gerçek uzun basma (adb)',
          );
        } else {
          checks.check('buluşma oluşturma ekranı açılıyor', sheetOk, how);
        }
        if (sheetOk) {
          await tester.enterText(titleField, 'Test buluşması');
          await pumpFor(tester, const Duration(milliseconds: 500));
          final invite = find.byKey(const Key('invite-u_ayse'));
          await tester.ensureVisible(invite);
          await tester.tap(invite);
          await pumpFor(tester, const Duration(milliseconds: 500));
          // Yarış modu (D67): aşağıda ayrıntı ekranında sıralama kartı aranır.
          final race = find.byKey(const Key('race-mode'));
          if (race.evaluate().isNotEmpty) {
            await tester.ensureVisible(race);
            await tester.tap(race);
            await pumpFor(tester, const Duration(milliseconds: 500));
          }
          await checkpoint(tester, '10_create_meetup');
          final create = find.byKey(const Key('create-meetup'));
          await tester.ensureVisible(create);
          // Harita performansı ölçümü (plan §9): dokunuştan buluşmanın uygulama
          // durumuna gelişine ve haritada sorgulanabilir olmasına kadar geçen süre
          // ayrı ayrı. Durum anı dinleyiciyle tam, çizim anı 250 ms'lik
          // yoklamayla ölçülür.
          final sw = Stopwatch()..start();
          int? stateMs;
          final stateSub = container.listen<AsyncValue<List<Meetup>>>(
            meetupsProvider,
            (_, next) {
              if (stateMs == null &&
                  (next.value ?? const <Meetup>[])
                      .any((m) => m.title == 'Test buluşması')) {
                stateMs = sw.elapsedMilliseconds;
              }
            },
          );
          await tester.tap(create);
          await pumpFor(tester, const Duration(seconds: 2));
          var titles = <String>[];
          final drawn = await waitUntil(tester, () async {
            final f = await rendered(tester, c, [MapLayers.meetupLayer]);
            pins = f.length;
            titles = [
              for (final x in f) '${(x['properties'] as Map?)?['title']}',
            ];
            return pins >= 2 && titles.contains('Test buluşması');
          }, timeout: const Duration(seconds: 20));
          final drawnMs = sw.elapsedMilliseconds;
          stateSub.close();
          debugPrint(
            'E2E_TIMING: yeni buluşma: duruma ${stateMs ?? '-'} ms, '
            'haritada ${drawn ? '$drawnMs ms' : 'yok (>$drawnMs ms)'}'
            '${drawn && stateMs != null ? ', çizim ${drawnMs - stateMs!} ms' : ''}',
          );
          checks.check(
            'yeni buluşma haritada (eskisiyle birlikte)',
            drawn,
            'pins=$pins [${titles.join(', ')}]',
          );
          await checkpoint(
            tester,
            '11_meetup_pins',
            before: () =>
                announcePin(tester, c, '11_meetup_pins', 'Test buluşması'),
          );
        }
      });

      await section(tester, checks, 'yarış modu', () async {
        // ------------------------ yarış modlu buluşma → sıralama kartı (D67)
        await toHome(tester);
        await tester.tap(find.text('Meetups'));
        await waitUntil(
          tester,
          () => find.byType(MeetupsScreen).evaluate().isNotEmpty,
          timeout: const Duration(seconds: 5),
        );
        final mine = find.text('Test buluşması');
        await waitUntil(
          tester,
          () => mine.evaluate().isNotEmpty,
          timeout: const Duration(seconds: 10),
        );
        if (!await tapIfPresent(tester, mine)) {
          checks.check('yeni buluşma “Buluşmalar” listesinde', false);
          return;
        }
        await waitUntil(
          tester,
          () => find.byType(MeetupDetailScreen).evaluate().isNotEmpty,
        );
        final card = find.byKey(const Key('race-card'));
        checks.check(
          'yarış modlu buluşmanın ayrıntısında sıralama kartı',
          await waitUntil(
            tester,
            () => card.evaluate().isNotEmpty,
            timeout: const Duration(seconds: 10),
          ),
        );
        if (card.evaluate().isNotEmpty) await tester.ensureVisible(card);
        await pumpFor(tester, const Duration(milliseconds: 600));
        await checkpoint(tester, '11b_race_detail');
        await back(tester);
        await back(tester);
      });

      await section(tester, checks, 'hayalet mod', () async {
        // ------------------------------------------------------- hayalet mod
        await tester.tap(find.byKey(const Key('ghost-toggle')));
        await pumpFor(tester, const Duration(seconds: 1));
        checks.check(
          'hayalet mod: uyarı görünüyor',
          find.textContaining('Ghost mode is on').evaluate().isNotEmpty,
        );
        checks.check(
          'hayalet mod: konumum sunucudan silindi',
          await waitUntil(
            tester,
            () async =>
                !(await backend.db.doc('locations/u_demo').get()).exists,
            timeout: const Duration(seconds: 10),
          ),
        );
        await checkpoint(tester, '12_ghost_mode');
        // Süreli hayalet mod (D134): şeride dokun → 1 saat → şeritte bitiş.
        if (await tapIfPresent(tester, find.byKey(const Key('ghost-pill')))) {
          await waitUntil(
            tester,
            () => find.byKey(const Key('ghost-for-hour')).evaluate().isNotEmpty,
            timeout: const Duration(seconds: 5),
          );
          await tapIfPresent(tester, find.byKey(const Key('ghost-for-hour')));
          checks.check(
            'süreli hayalet mod: şeritte bitiş saati',
            await waitUntil(
              tester,
              () => find.textContaining('Ghost mode is on — nobody sees you · until')
                  .evaluate()
                  .isNotEmpty,
              timeout: const Duration(seconds: 5),
            ),
          );
        } else {
          checks.check('hayalet mod şeridi dokunulabilir', false);
        }
        await tester.tap(find.byKey(const Key('ghost-toggle')));
        await pumpFor(tester, const Duration(seconds: 1));
        checks.check(
          'hayalet mod kapanınca konum tekrar paylaşılıyor',
          await waitUntil(
            tester,
            () async => (await backend.db.doc('locations/u_demo').get()).exists,
            timeout: const Duration(seconds: 15),
          ),
        );
      });

      await section(tester, checks, 'durum', () async {
        // ------------------------------------- "ne yapıyorum" durumu (D53)
        await toHome(tester);
        await tester.tap(find.byKey(const Key('status-button')));
        final opened = await waitUntil(
          tester,
          () => find.byType(StatusSheet).evaluate().isNotEmpty,
          timeout: const Duration(seconds: 5),
        );
        checks.check('“Durumun” düğmesi durum kartını açtı', opened);
        if (!opened) return;
        await onScreen(tester, find.byKey(const Key('status-share')));
        await tester.tap(find.byKey(const Key('status-preset-available')));
        await tester.tap(find.byKey(const Key('status-hours-1')));
        await pumpFor(tester, const Duration(milliseconds: 400));
        await checkpoint(tester, '12a_status_sheet');
        final share = find.byKey(const Key('status-share'));
        await tester.ensureVisible(share);
        await tester.tap(share);
        checks.check(
          'durum paylaşıldı: sunucuda kayıt + haritada “Müsaitim” çipi',
          await waitUntil(
            tester,
            () async {
              final d = await backend.db.doc('statuses/u_demo').get();
              return d.data()?['preset'] == 'available' &&
                  find.byKey(const Key('my-status-pill')).evaluate().isNotEmpty;
            },
            timeout: const Duration(seconds: 15),
          ),
        );
        await pumpFor(tester, const Duration(seconds: 2));
        await checkpoint(tester, '12b_status_on_map');
        // Kendi avatarıma dokunmak da aynı kartı açar; burada çipten açıp kaldır.
        final pill = find.byKey(const Key('my-status-pill'));
        await tester.tap(
          pill.evaluate().isNotEmpty ? pill : find.byKey(const Key('status-button')),
        );
        await waitUntil(
          tester,
          () => find.byKey(const Key('status-clear')).evaluate().isNotEmpty,
          timeout: const Duration(seconds: 5),
        );
        // Kimler görsün (D136): Ayşe'den gizle → sunucuda işaret → geri aç.
        final audience = find.byKey(const Key('status-audience'));
        await onScreen(tester, audience);
        if (audience.evaluate().isNotEmpty) {
          await tester.ensureVisible(audience);
          await tester.tap(audience);
          final box = find.byKey(const Key('audience-u_ayse'));
          final shown = await waitUntil(
            tester,
            () => box.evaluate().isNotEmpty,
            timeout: const Duration(seconds: 5),
          );
          checks.check('“Kimler görsün” ekranında Ayşe', shown);
          if (shown) {
            Future<Object?> flag() async => (await backend.db
                    .doc('users/u_demo/friends/u_ayse')
                    .get(const GetOptions(source: Source.server)))
                .data()?['noStatus'];
            await tester.tap(box);
            checks.check(
              'durum Ayşe’den gizlendi (sunucuda noStatus)',
              await waitUntil(tester, () async => await flag() == true,
                  timeout: const Duration(seconds: 10)),
            );
            await checkpoint(tester, '12c_status_audience');
            await tester.tap(box);
            checks.check(
              'durum Ayşe’ye yeniden açıldı',
              await waitUntil(tester, () async => await flag() == false,
                  timeout: const Duration(seconds: 10)),
            );
            await back(tester);
            await waitUntil(
              tester,
              () => find.byKey(const Key('status-clear')).evaluate().isNotEmpty,
              timeout: const Duration(seconds: 5),
            );
          }
        } else {
          checks.check('durum kartında “Kimler görsün” satırı', false);
        }
        final clear = find.byKey(const Key('status-clear'));
        await onScreen(tester, clear);
        if (clear.evaluate().isNotEmpty) {
          await tester.ensureVisible(clear);
          await tester.tap(clear);
        }
        checks.check(
          'durum kaldırıldı',
          await waitUntil(
            tester,
            () async =>
                !(await backend.db.doc('statuses/u_demo').get()).exists &&
                find.byKey(const Key('my-status-pill')).evaluate().isEmpty,
            timeout: const Duration(seconds: 15),
          ),
        );
        await toHome(tester);
      });

      await section(tester, checks, 'Geliyorum', () async {
        // --------------- müsait arkadaşa "Geliyorum 👋" → geri al (D65)
        await toHome(tester);
        await tester.tap(find.text('Friends'));
        await waitUntil(
          tester,
          () => find.byType(FriendsScreen).evaluate().isNotEmpty,
          timeout: const Duration(seconds: 5),
        );
        final mehmet = find.text('Mehmet Kaya');
        await waitUntil(
          tester,
          () => mehmet.evaluate().isNotEmpty,
          timeout: const Duration(seconds: 10),
        );
        await tester.tap(mehmet.last);
        await waitUntil(
          tester,
          () => find.byType(FriendSheet).evaluate().isNotEmpty,
          timeout: const Duration(seconds: 5),
        );
        final coming = find.byKey(const Key('reply-coming'));
        checks.check(
          'müsait arkadaşın kartında “Geliyorum 👋” düğmesi',
          await waitUntil(
            tester,
            () => coming.evaluate().isNotEmpty,
            timeout: const Duration(seconds: 10),
          ),
        );
        if (coming.evaluate().isEmpty) return;
        await tester.ensureVisible(coming);
        await tester.tap(coming);
        final reply = backend.db.doc('statuses/u_mehmet/replies/u_demo');
        final sent = find.byKey(const Key('reply-sent'));
        checks.check(
          '“Geliyorum” gönderildi: sunucuda kayıt + kartta onay',
          await waitUntil(
            tester,
            () async => (await reply.get()).exists && sent.evaluate().isNotEmpty,
            timeout: const Duration(seconds: 15),
          ),
        );
        await checkpoint(tester, '12c_reply_sent');
        final undo = find.byKey(const Key('reply-cancel'));
        if (undo.evaluate().isNotEmpty) {
          await tester.ensureVisible(undo);
          await tester.tap(undo);
        }
        checks.check(
          '“Geliyorum” geri alındı',
          await waitUntil(
            tester,
            () async => !(await reply.get()).exists && coming.evaluate().isNotEmpty,
            timeout: const Duration(seconds: 15),
          ),
        );
      });

      await section(tester, checks, 'konum şeridi', () async {
        // ------------ konum izni kapanınca şerit → dokun → izin → kalkar (D64)
        await toHome(tester);
        final tracker = container.read(locationTrackerProvider.notifier);
        final pill = find.byKey(const Key('pill-location-off'));
        try {
          gps.access = LocationAccess.denied;
          // Uygulama öne gelince de izni böyle yeniler.
          await tracker.refreshAccess();
          checks.check(
            'konum izni kapanınca haritada “konum kapalı” şeridi',
            await waitUntil(
              tester,
              () => pill.evaluate().isNotEmpty,
              timeout: const Duration(seconds: 5),
            ),
          );
          await checkpoint(tester, '12d_location_off');
          if (pill.evaluate().isNotEmpty) {
            await tester.tap(pill);
            await waitUntil(
              tester,
              () => find.text('Allow').evaluate().isNotEmpty,
              timeout: const Duration(seconds: 5),
            );
            await tapIfPresent(tester, find.text('Allow'));
          }
          checks.check(
            'şeride dokununca açıklama → izin → şerit kalktı',
            await waitUntil(
              tester,
              () => pill.evaluate().isEmpty,
              timeout: const Duration(seconds: 10),
            ),
          );
        } finally {
          gps.access = LocationAccess.always;
          await tracker.refreshAccess();
        }
      });

      await section(tester, checks, 'yer arama', () async {
        // ----------- arama çubuğu → "mcdonald's" → yer kartı → yol tarifi (D51-52)
        await toHome(tester);
        await tester.tap(find.byKey(const Key('map-search')));
        checks.check(
          'arama çubuğu yer arama ekranını açtı',
          await waitUntil(
            tester,
            () => find.byType(PlaceSearchScreen).evaluate().isNotEmpty,
            timeout: const Duration(seconds: 5),
          ),
        );
        // Kategori kısayolu (D56): yazmadan yakındaki kafeler.
        final cafeChip = find.byKey(const Key('category-cafe'));
        if (await waitUntil(tester, () => cafeChip.evaluate().isNotEmpty,
            timeout: const Duration(seconds: 3))) {
          await tester.tap(cafeChip);
          final cafes = await waitUntil(
            tester,
            () => find.text('Starbucks').evaluate().isNotEmpty,
            timeout: const Duration(seconds: 10),
          );
          checks.check(
            'yer arama: ☕ Kafe kısayolu yazmadan yakındaki kafeleri listeledi',
            cafes &&
                find.text('Kahve Dünyası').evaluate().isNotEmpty &&
                find.text("McDonald's").evaluate().isEmpty,
            'Starbucks=$cafes',
          );
          await checkpoint(tester, '12c0_place_category');
        } else {
          checks.check('yer arama: kategori çipleri görünüyor', false, 'category-cafe yok');
        }
        await tester.enterText(
          find.byKey(const Key('place-search-field')),
          "mcdonald's",
        );
        final first = find.byKey(const Key('place-result-0'));
        // Kafe sonuçları hâlâ listede olabilir: ilk satır değil, aranan yerler
        // gelene kadar beklenir.
        var n = 0;
        final listed = await waitUntil(
          tester,
          () {
            n = find.text("McDonald's").evaluate().length;
            return first.evaluate().isNotEmpty && n >= 3;
          },
          timeout: const Duration(seconds: 15),
        );
        checks.check(
          'yer arama: yakındaki McDonald\'s şubeleri listelendi',
          listed && n >= 3,
          'sonuç=$n',
        );
        await checkpoint(tester, '12c_place_search');
        if (!listed) {
          await toHome(tester);
          return;
        }
        await tester.tap(first);
        checks.check(
          'sonuca dokununca haritada yer kartı açıldı',
          await waitUntil(
            tester,
            () => find.byType(PlaceSheet).evaluate().isNotEmpty,
            timeout: const Duration(seconds: 8),
          ),
        );
        var placePins = 0;
        checks.check(
          'seçilen yer haritada iğneyle gösterildi',
          await waitUntil(tester, () async {
            placePins = await count(tester, c, [MapLayers.placeLayer]);
            return placePins > 0;
          }, timeout: const Duration(seconds: 15)),
          'pins=$placePins',
        );
        await checkpoint(tester, '12d_place_sheet');
        final directions = find.byKey(const Key('place-directions'));
        if (directions.evaluate().isEmpty) {
          checks.check('yer kartında “Yol tarifi” düğmesi', false);
          await toHome(tester);
          return;
        }
        await tester.tap(directions);
        final navFinder = find.byType(NavigationScreen);
        checks.check(
          '“Yol tarifi” yere navigasyonu açtı',
          await waitUntil(
            tester,
            () => navFinder.evaluate().isNotEmpty,
            timeout: const Duration(seconds: 8),
          ),
        );
        if (navFinder.evaluate().isNotEmpty) {
          final nav = tester.state<NavigationScreenState>(navFinder);
          checks.check(
            'yere navigasyon: rota + kalan mesafe hesaplandı',
            await waitUntil(
              tester,
              () =>
                  nav.debugLayers?.ready == true &&
                  nav.debugSnapshot.remainingM != null,
              timeout: const Duration(seconds: 60),
            ),
            'remaining=${nav.debugSnapshot.remainingM?.round()} m',
          );
          checks.check(
            'toplu taşıma (Google Maps) ve adımlar düğmeleri görünüyor',
            find.byKey(const Key('nav-transit')).evaluate().isNotEmpty &&
                find.byKey(const Key('nav-steps')).evaluate().isNotEmpty,
          );
          await checkpoint(tester, '12e_place_navigation');
          // Canlı yönlendirme (D147): Başlat → üst bant; Bitir → önizleme,
          // rota haritada kalır.
          if (await tapIfPresent(tester, find.byKey(const Key('nav-start')))) {
            checks.check(
              'yol tarifi: Başlat canlı yönlendirmeyi açtı (bant + Bitir)',
              await waitUntil(
                tester,
                () =>
                    nav.debugActive &&
                    find.byKey(const Key('nav-banner')).evaluate().isNotEmpty &&
                    find.byKey(const Key('nav-end')).evaluate().isNotEmpty,
                timeout: const Duration(seconds: 8),
              ),
            );
            await checkpoint(tester, '12f_guidance');
            await tapIfPresent(tester, find.byKey(const Key('nav-end')));
            var routeLines = 0;
            final nc = nav.debugController;
            final back = await waitUntil(tester, () async {
              if (nav.debugActive) return false;
              if (find.byKey(const Key('nav-start')).evaluate().isEmpty) return false;
              if (nc == null) return true;
              routeLines = await count(tester, nc, [MapLayers.routeLayer]);
              return routeLines > 0;
            }, timeout: const Duration(seconds: 15));
            checks.check(
              'yol tarifi: Bitir önizlemeye döndü, rota haritada kaldı',
              back,
              'route=$routeLines',
            );
          } else {
            checks.check('yol tarifi: Başlat düğmesi görünüyor', false);
          }
        }
        await toHome(tester);
      });

      await section(tester, checks, 'arkadaşlık isteği', () async {
        // ------------------------------------------- arkadaşlık isteği kabul
        await tester.tap(find.text('Friends'));
        checks.check(
          'arkadaş listesi açıldı (“Arkadaşlar” yazısına dokunarak)',
          await waitUntil(
            tester,
            () => find.byType(FriendsScreen).evaluate().isNotEmpty,
            timeout: const Duration(seconds: 5),
          ),
        );
        await waitUntil(
          tester,
          () => find.byKey(const Key('accept-u_deniz')).evaluate().isNotEmpty,
          timeout: const Duration(seconds: 10),
        );
        await checkpoint(tester, '13_friends');
        if (await tapIfPresent(
          tester,
          find.byKey(const Key('accept-u_deniz')),
        )) {
          checks.check(
            'arkadaşlık isteği kabul edildi',
            await waitUntil(
              tester,
              () async =>
                  (await backend.db.doc('users/u_demo/friends/u_deniz').get())
                      .exists,
            ),
          );
        } else {
          checks.check('gelen arkadaşlık isteği görünüyor', false);
        }
        await back(tester);
        // D71: konumunu görebilen yeni biri haritada şeritte bildirilir;
        // kapatılınca gider (sonraki adımların görüntüsünü de kapatmasın).
        checks.check(
          'yeni izleyici uyarısı haritada',
          await waitUntil(
            tester,
            () => find.byKey(const Key('viewer-notice-new')).evaluate().isNotEmpty,
            timeout: const Duration(seconds: 10),
          ),
        );
        await tapIfPresent(tester, find.byKey(const Key('viewer-notice-dismiss')));
        checks.check(
          'yeni izleyici uyarısı kapatıldı',
          await waitUntil(
            tester,
            () => find.byKey(const Key('viewer-notice-new')).evaluate().isEmpty,
            timeout: const Duration(seconds: 5),
          ),
        );
      });

      await section(tester, checks, 'birebir sohbet', () async {
        // ------------------------------------- kişi kartından sohbete (D130)
        // Uygulamanın toplu yazımı (mesaj + iki tarafın sohbet dizini):
        // Firebase kolunda gerçek kurallardan geçmeli.
        await toHome(tester);
        await tester.tap(find.text('Friends'));
        await waitUntil(
          tester,
          () => find.byType(FriendsScreen).evaluate().isNotEmpty,
          timeout: const Duration(seconds: 5),
        );
        await tester.tap(find.text('Ayşe Yılmaz').last);
        await waitUntil(
          tester,
          () => find.byKey(const Key('friend-chat')).evaluate().isNotEmpty,
          timeout: const Duration(seconds: 5),
        );
        final open = find.byKey(const Key('friend-chat'));
        await tester.ensureVisible(open);
        await pumpFor(tester, const Duration(milliseconds: 300));
        await tester.tap(open);
        final opened = await waitUntil(
          tester,
          () => find.byKey(const Key('chat-input')).evaluate().isNotEmpty,
          timeout: const Duration(seconds: 8),
        );
        checks.check('kişi kartından birebir sohbet açıldı', opened, screenState(tester));
        if (opened) {
          const text = 'E2E merhaba 👋';
          await tester.enterText(find.byKey(const Key('chat-input')), text);
          await tester.tap(find.byKey(const Key('chat-send')));
          // Sunucudan okunur: kurallar reddederse yerel kopya sayılmaz.
          checks.check(
            'birebir mesaj gönderildi (mesaj ve iki tarafın dizini)',
            await waitUntil(
              tester,
              () async {
                final q = await backend.db
                    .collection('chats/u_ayse~u_demo/messages')
                    .where('from', isEqualTo: 'u_demo')
                    .get(const GetOptions(source: Source.server));
                // Dizinin yalnız sahibi okur: Ayşe'ninkini ben okuyamam. İki
                // taraf aynı toplu yazımda: benimki sunucudaysa onunki de.
                final t = await backend.db
                    .doc('users/u_demo/threads/u_ayse')
                    .get(const GetOptions(source: Source.server));
                return q.docs.any((d) => d.data()['text'] == text) &&
                    t.data()?['from'] == 'u_demo';
              },
              timeout: const Duration(seconds: 15),
            ),
          );
          // Sunucu onayı ilk denemede gelirse ekran henüz bir kare çizmemiş
          // olabilir (CI #57): kısa süre beklenir.
          checks.check(
            'mesaj sohbette görünüyor',
            await waitUntil(
              tester,
              () => find
                  .descendant(of: find.byType(DirectChatScreen), matching: find.text(text))
                  .evaluate()
                  .isNotEmpty,
              timeout: const Duration(seconds: 5),
            ),
          );
          await checkpoint(tester, '13b_direct_chat');

          // D142: çevrimdışıyken yazım sunucu onayını bağlantı gelene dek
          // bekler; uygulama kutuyu kilitlememeli, mesaj kuyrukta kalıp
          // bağlantı gelince gitmeli. Gerçek Firestore istemcisiyle denenir.
          if (backend.config.backend == BackendMode.emulator) {
            const queued = 'E2E çevrimdışı 📴';
            await backend.db.disableNetwork();
            try {
              await tester.enterText(find.byKey(const Key('chat-input')), queued);
              await tester.tap(find.byKey(const Key('chat-send')));
              String state() {
                final send = find.byKey(const Key('chat-send')).evaluate();
                final input = find.byKey(const Key('chat-input')).evaluate();
                if (send.isEmpty || input.isEmpty) return 'kutu yok';
                final enabled = (send.single.widget as IconButton).onPressed != null;
                final text = (input.single.widget as TextField).controller?.text ?? '';
                return 'enabled=$enabled text="$text"';
              }

              checks.check(
                'çevrimdışı: mesaj kuyrukta, yazma kutusu kilitlenmedi (D142)',
                await waitUntil(
                  tester,
                  () => state() == 'enabled=true text=""',
                  timeout: const Duration(seconds: 10),
                ),
                state(),
              );
            } finally {
              await backend.db.enableNetwork();
            }
            checks.check(
              'bağlantı gelince kuyruktaki mesaj sunucuda (D142)',
              await waitUntil(
                tester,
                () async {
                  final q = await backend.db
                      .collection('chats/u_ayse~u_demo/messages')
                      .where('from', isEqualTo: 'u_demo')
                      .get(const GetOptions(source: Source.server));
                  return q.docs.any((d) => d.data()['text'] == queued);
                },
                timeout: const Duration(seconds: 20),
              ),
            );
          }
        }
        await toHome(tester);
      });

      await section(tester, checks, 'ayarlar + dil', () async {
        // --------------------------------- ayarlar: kim görüyor + dil değişimi
        await tapSettingsTab(tester);
        checks.check(
          'ayarlar açıldı',
          await waitUntil(
            tester,
            () => find.byType(SettingsScreen).evaluate().isNotEmpty,
            timeout: const Duration(seconds: 5),
          ),
        );
        // Pil tasarrufu (D131): Android'de yerel kanal durumu ve üreticiyi
        // veriyor (Ayarlar'daki uyarı satırı buna bakar).
        if (Platform.isAndroid) {
          final battery = await const ChannelBatteryOptimization().status();
          checks.check(
            'pil kısıtlaması okunuyor',
            battery.manufacturer.isNotEmpty,
            'optimized=${battery.optimized} restricted=${battery.restricted} '
                '${battery.manufacturer}',
          );
        }
        await tapIfPresent(tester, find.byKey(const Key('who-sees-me')));
        await waitUntil(
          tester,
          () => find.byType(VisibilityScreen).evaluate().isNotEmpty,
          timeout: const Duration(seconds: 5),
        );
        if (find.byType(VisibilityScreen).evaluate().isNotEmpty) {
          await tapIfPresent(tester, find.byKey(const Key('share-u_ayse')));
          checks.check(
            'kişi bazında konum paylaşımı kapatılabiliyor',
            await waitUntil(tester, () async {
              final d = await backend.db
                  .doc('users/u_demo/friends/u_ayse')
                  .get();
              return d.data()?['shareLocation'] == false;
            }),
          );
          await checkpoint(tester, '14_who_sees_me');
          await tapIfPresent(tester, find.byKey(const Key('share-u_ayse')));
          await back(tester);
        } else {
          checks.check('“Konumumu kimler görüyor” ekranı açıldı', false);
        }
        final tr = find.text('TR');
        // Gizlilik kartı uzadı (Yerlerim, Bugün, Pil; D111, D115, D116): dil
        // seçici kısa ekranda tembel listede henüz kurulmamış olabilir
        // (iOS CI #49).
        if (tr.hitTestable().evaluate().isEmpty) {
          await tester.scrollUntilVisible(
            tr.hitTestable(),
            300,
            scrollable: find
                .byWidgetPredicate(
                  (w) => w is Scrollable && w.axisDirection == AxisDirection.down,
                )
                .first,
          );
        }
        await tester.ensureVisible(tr);
        await tester.tap(tr);
        await pumpFor(tester, const Duration(seconds: 1));
        checks.check(
          'dil Türkçe’ye geçti',
          find.text('Ayarlar').evaluate().isNotEmpty,
        );
        await checkpoint(tester, '15_settings_tr');
        await back(tester);
        // Ayşe'ye paylaşım kapatılıp yeniden açıldı: yeni izleyici sayılır
        // (D71); şerit harita görüntüsünü kapatmasın.
        await tapIfPresent(tester, find.byKey(const Key('viewer-notice-dismiss')));
        checks.check(
          'harita ekranı Türkçe',
          find.text('Yürüyüş').evaluate().isNotEmpty,
        );
        await checkpoint(
          tester,
          '16_map_tr',
          before: () => announcePin(tester, c, '16_map_tr', 'Test buluşması'),
        );
      });

      await section(tester, checks, 'koyu tema', () async {
        // ----------- koyu tema: uygulama koyu, harita ve denetimleri açık (D77)
        // Önceki bölümde dil Türkçe'ye geçti.
        Future<bool> openSettings() async {
          await toHome(tester);
          await tapSettingsTab(tester);
          return waitUntil(
            tester,
            () => find.byType(SettingsScreen).evaluate().isNotEmpty,
            timeout: const Duration(seconds: 5),
          );
        }

        Future<void> pick(IconData icon) async {
          final seg = find.descendant(
            of: find.byKey(const Key('theme-mode')),
            matching: find.byIcon(icon),
          );
          // Ayarlar uzun ve tembel kurulan bir liste: seçici ekran dışındaysa
          // henüz ağaçta yok (iOS simülatörünün kısa ekranında CI #44).
          if (seg.hitTestable().evaluate().isEmpty) {
            await tester.scrollUntilVisible(
              seg.hitTestable(),
              300,
              scrollable: find
                  .byWidgetPredicate(
                    (w) => w is Scrollable && w.axisDirection == AxisDirection.down,
                  )
                  .first,
            );
          }
          await tester.tap(seg);
          await pumpFor(tester, const Duration(seconds: 1));
        }

        if (!await openSettings()) {
          checks.check('ayarlar açıldı (koyu tema)', false);
          return;
        }
        try {
          await pick(Icons.dark_mode_outlined);
          checks.check(
            'Ayarlar → Görünüm → Koyu: uygulama koyu temada',
            Theme.of(tester.element(find.byType(SettingsScreen))).brightness ==
                Brightness.dark,
          );
          await checkpoint(tester, '16a_settings_dark');
          await back(tester);
          await tapIfPresent(tester, find.byKey(const Key('viewer-notice-dismiss')));
          await pumpFor(tester, const Duration(seconds: 1));
          final chrome = find.byKey(const Key('status-button'));
          checks.check(
            'koyu temada harita denetimleri açık renkte kalıyor',
            chrome.evaluate().isNotEmpty &&
                Theme.of(tester.element(chrome)).brightness == Brightness.light,
          );
          var roads = 0;
          checks.check(
            'koyu temada harita karoları çizili',
            await waitUntil(
              tester,
              () async {
                final m = await layerCounts(tester, c);
                roads = sumWhere(m, (k) => k.startsWith('road'));
                return roads > 0;
              },
              timeout: const Duration(seconds: 20),
            ),
            'roads=$roads',
          );
          // CI bu görüntüde haritanın açık renkli çizildiğini piksel olarak denetler.
          await checkpoint(tester, '16b_dark_map');
        } finally {
          // Sonraki bölümler ve görüntüler için sisteme dön.
          if (find.byType(SettingsScreen).evaluate().isNotEmpty || await openSettings()) {
            await pick(Icons.brightness_auto_outlined);
            await back(tester);
          }
        }
      });

      await section(tester, checks, 'harita teması', () async {
        // ----- Gece temasına geç: stil yeniden yüklenir; karolar, avatarlar ve
        // buluşma iğneleri geri gelmeli. Sonra Pastel'e dön (D87).
        Future<bool> pickTheme(String id) async {
          await toHome(tester);
          await tapSettingsTab(tester);
          await waitUntil(
            tester,
            () => find.byType(SettingsScreen).evaluate().isNotEmpty,
            timeout: const Duration(seconds: 5),
          );
          final card = find.byKey(Key('map-theme-$id'));
          await tester.scrollUntilVisible(
            card.hitTestable(),
            300,
            scrollable: find
                .byWidgetPredicate(
                  (w) => w is Scrollable && w.axisDirection == AxisDirection.down,
                )
                .first,
          );
          await tester.tap(card);
          await pumpFor(tester, const Duration(milliseconds: 600));
          await back(tester);
          await tapIfPresent(tester, find.byKey(const Key('viewer-notice-dismiss')));
          return true;
        }

        // Kamera nereye bakıyorsa: önce ekranda olan katmanlar sonra da olmalı.
        final basePeople = await count(tester, c, [MapLayers.peopleLayer]);
        final basePins = await count(tester, c, [MapLayers.meetupLayer]);

        Future<(bool, String)> reloaded(MapLayers? before) async {
          var roads = 0, people = 0, pins = 0;
          final ok = await waitUntil(
            tester,
            () async {
              final l = home.debugLayers;
              if (l == null || identical(l, before) || !l.ready) return false;
              final m = await layerCounts(tester, c);
              roads = sumWhere(m, (k) => k.startsWith('road'));
              people = await count(tester, c, [MapLayers.peopleLayer]);
              pins = await count(tester, c, [MapLayers.meetupLayer]);
              return roads > 0 && (people > 0 || basePeople == 0) && (pins > 0 || basePins == 0);
            },
            timeout: const Duration(seconds: 45),
            step: const Duration(seconds: 2),
          );
          return (ok, 'roads=$roads people=$people/$basePeople pins=$pins/$basePins');
        }

        final before = home.debugLayers;
        try {
          await pickTheme('night');
          final (ok, info) = await reloaded(before);
          checks.check(
            'Gece teması: stil yeniden yüklendi; karolar, avatarlar, iğneler yerinde',
            ok,
            info,
          );
          await pumpFor(tester, const Duration(seconds: 2));
          // CI bu görüntüde gece renklerini piksel olarak arar.
          await checkpoint(tester, '16c_night_map');
        } finally {
          final night = home.debugLayers;
          await pickTheme('pastel');
          final (ok, info) = await reloaded(night);
          checks.check('Pastel temaya dönüldü, harita yine tam', ok, info);
        }
      });

      await section(tester, checks, 'yalnız semt', () async {
        // ----- D110: arkadaş konumunu yalnız semt olarak açınca haritada ~800 m'lik
        // yarı saydam bir daire çizilir. Dairenin yarıçapı zoom'a bağlı bir
        // ifade; yerel haritanın onu kabul edip çizdiğini burada görüyoruz.
        // Yalnız demo modunda: Ayşe'nin belgesine onun adına yazmak gerekiyor.
        if (backend.config.backend != BackendMode.mock) return;
        await toHome(tester);
        final db = backend.db;
        final ayse = (await db.doc('locations/u_ayse').get()).data();
        if (ayse == null) {
          checks.check('yalnız semt: Ayşe\'nin konumu var', false);
          return;
        }
        final cell = ApproxGrid.cellCenter(
          GeoPoint((ayse['lat'] as num).toDouble(), (ayse['lng'] as num).toDouble()),
        );
        await db.doc('approxLocations/u_ayse').set({
          'lat': cell.lat,
          'lng': cell.lng,
          'updatedAt': Timestamp.now(),
        });
        await db.doc('users/u_ayse/friends/u_demo').update({'approx': true});
        try {
          var circles = 0;
          final ok = await waitUntil(
            tester,
            () async {
              circles = await count(tester, c, [MapLayers.approxLayer]);
              return circles > 0;
            },
            timeout: const Duration(seconds: 20),
            step: const Duration(seconds: 1),
          );
          checks.check('yalnız semt: arkadaşın alanı haritada daire olarak çizildi', ok,
              'circles=$circles');
          await checkpoint(tester, '16d_approx_area');
        } finally {
          await db.doc('users/u_ayse/friends/u_demo').update({'approx': false});
          await db.doc('approxLocations/u_ayse').delete();
        }
        var left = -1;
        checks.check(
          'yalnız semt kalkınca daire de kalkar',
          await waitUntil(
            tester,
            () async => (left = await count(tester, c, [MapLayers.approxLayer])) == 0,
            timeout: const Duration(seconds: 20),
            step: const Duration(seconds: 1),
          ),
          'circles=$left',
        );
      });

      await section(tester, checks, 'çevrimdışı harita', () async {
        // ------------------------------------------------ D151: bölge indirme
        // Ekran Ayarlar'dan açılır; gerçek indirme küçük bir alanla (300 m)
        // doğrudan denenir: 20 km'lik bölge CI'da gereksiz yük.
        if (backend.config.backend != BackendMode.mock) return;
        await toHome(tester);
        await tapSettingsTab(tester);
        await waitUntil(tester, () => find.byKey(const Key('offline-maps')).evaluate().isNotEmpty,
            timeout: const Duration(seconds: 5));
        final entry = find.byKey(const Key('offline-maps'));
        await tester.ensureVisible(entry);
        await pumpFor(tester, const Duration(milliseconds: 300));
        await tester.tap(entry);
        checks.check(
          'çevrimdışı harita ekranı açıldı',
          await waitUntil(
            tester,
            () => find.byKey(const Key('offline-download')).evaluate().isNotEmpty,
            timeout: const Duration(seconds: 5),
          ),
        );
        const maps = MapLibreOfflineMaps();
        final center = container.read(locationTrackerProvider).point ??
            backend.seed?.center ??
            const GeoPoint(41.0082, 28.9784);
        OfflineArea? area;
        String detail = '';
        try {
          area = await maps
              .download(
                center: center,
                radiusM: 300,
                name: 'E2E',
                styleJson: container.read(mapStyleProvider),
              )
              .timeout(const Duration(seconds: 90));
          detail = 'bytes=${area.bytes} complete=${area.complete}';
        } catch (e) {
          detail = '$e'.split('\n').first;
          // Takılırsa nerede kaldığı görünsün.
          try {
            for (final a in await maps.list()) {
              detail += ' · ${a.name}: bytes=${a.bytes} complete=${a.complete}';
              if (a.name == 'E2E') await maps.delete(a.id);
            }
          } catch (_) {}
        }
        checks.check('çevrimdışı bölge indirildi (karolar veritabanında)',
            area != null && area.complete && area.bytes > 0, detail);
        if (area != null) {
          final listed = (await maps.list()).any((a) => a.id == area!.id && a.name == 'E2E');
          await maps.delete(area.id);
          final gone = !(await maps.list()).any((a) => a.id == area!.id);
          checks.check('çevrimdışı bölge listelendi ve silindi', listed && gone,
              'listed=$listed gone=$gone');
        }
      });

      await section(tester, checks, 'arka plandan dönüş', () async {
        // ----------------------------- arka plana git, geri gel (yalnız Android)
        // Uygulama öne dönünce harita kendiliğinden tam olarak yeniden çiziliyor
        // mu? (Eski SurfaceView/sanal ekran modunda MapLibre'nin çizicisi bu
        // dönüşte sıfırlanıp harita boş kalıyordu, bkz. DECISIONS D33.)
        // Ekranda gerçekten çizili olup olmadığını CI betiği 17_after_resume
        // görüntüsünün piksellerinden ölçer.
        if (!Platform.isAndroid) return;
        await toHome(tester);
        if (friendsView != null) {
          await c.moveCamera(CameraUpdate.newCameraPosition(friendsView));
          await pumpFor(tester, const Duration(seconds: 2));
        }
        // Test bağlayıcısı normalde yalnızca pump ile kare çizer; burada gerçek
        // uygulama gibi istenen her kareyi çizsin ki ekran görüntüsü haritanın
        // o anki halini göstersin.
        final binding = tester.binding as LiveTestWidgetsFlutterBinding;
        final policy = binding.framePolicy;
        binding.framePolicy =
            LiveTestWidgetsFlutterBindingFramePolicy.fullyLive;
        try {
          AppLifecycleState? state() =>
              SchedulerBinding.instance.lifecycleState;
          debugPrint('E2E_ACTION:resume');
          final wentBg = await waitLifecycle(
            tester,
            () => state() != AppLifecycleState.resumed,
            timeout: const Duration(seconds: 15),
          );
          final cameBack = await waitLifecycle(
            tester,
            () => state() == AppLifecycleState.resumed,
            timeout: const Duration(seconds: 40),
          );
          checks.check(
            'uygulama arka plana gidip geri geldi',
            wentBg && cameBack,
            'arka plan=$wentBg, geri=$cameBack',
          );
          final roadLayers = [
            for (final id in styleLayerIds())
              if (id.startsWith('road')) id,
          ];
          final t0 = DateTime.now();
          var roads = 0;
          var people = 0;
          final redrawn = await waitUntil(
            tester,
            () async {
              roads = await count(tester, c, roadLayers);
              people = await count(tester, c, [MapLayers.peopleLayer]);
              return roads > 0 && people > 0;
            },
            timeout: const Duration(seconds: 30),
            step: const Duration(seconds: 1),
          );
          final took = DateTime.now().difference(t0).inMilliseconds / 1000;
          checks.check(
            'arka plandan dönünce harita yeniden çizildi (yol + avatar)',
            redrawn,
            'roads=$roads people=$people, ${took.toStringAsFixed(1)} sn',
          );
          await checkpoint(tester, '17_after_resume');
        } finally {
          binding.framePolicy = policy;
        }
      });

      await section(tester, checks, 'hesap silme', () async {
        // ---------------- "Hesabımı sil" (D38, D94). En sonda: oturum biter.
        // Firebase emulator kolunda e2e.sh ayrıca emulator'e yönetici
        // yetkisiyle bakar (firebase/scripts/check_deleted.mjs): Auth kaydı ve
        // bütün veriler gerçekten gitmiş mi. Mock modda burada bakılır.
        await toHome(tester);
        await tapSettingsTab(tester);
        if (!await waitUntil(
          tester,
          () => find.byType(SettingsScreen).evaluate().isNotEmpty,
          timeout: const Duration(seconds: 5),
        )) {
          checks.check('ayarlar açıldı (hesap silme)', false);
          return;
        }
        final uid = backend.auth.currentUser?.uid ?? 'u_demo';
        final delete = find.byKey(const Key('delete-account'));
        await tester.scrollUntilVisible(
          delete.hitTestable(),
          300,
          scrollable: find
              .byWidgetPredicate(
                (w) => w is Scrollable && w.axisDirection == AxisDirection.down,
              )
              .first,
        );
        await tester.tap(delete);
        final confirm = find.byKey(const Key('confirm-delete-account'));
        checks.check(
          'hesap silme: önce onay soruluyor',
          await waitUntil(
            tester,
            () => confirm.evaluate().isNotEmpty,
            timeout: const Duration(seconds: 5),
          ),
        );
        if (confirm.evaluate().isEmpty) return;
        await checkpoint(tester, '18_delete_confirm');
        await tester.tap(confirm);
        checks.check(
          'hesap silindi → giriş ekranı',
          await waitUntil(
            tester,
            () => demoChip.evaluate().isNotEmpty && backend.auth.currentUser == null,
            timeout: const Duration(seconds: 60),
          ),
          screenState(tester),
        );
        // Bildirim, giriş ekranı göründükten sonra, telefondaki kayıtlar (yerler,
        // "Bugün") da silinince çıkıyor: hemen değil, gelene kadar bekle (CI #50
        // iOS'ta giriş ekranı bildirimden önce geldi).
        checks.check(
          'hesap silindi bildirimi',
          await waitUntil(
            tester,
            () =>
                find.textContaining('Hesabın silindi').evaluate().isNotEmpty ||
                find.textContaining('account has been deleted').evaluate().isNotEmpty,
            timeout: const Duration(seconds: 10),
          ),
        );
        await checkpoint(tester, '18_deleted');
        debugPrint('E2E_DELETED_UID:$uid');
        if (backend.config.backend != BackendMode.mock) return;
        // Mock: kurallar yok, veritabanına doğrudan bakılabilir.
        final db = backend.db;
        final left = <String>[
          for (final path in [
            'users/$uid',
            'locations/$uid',
            'statuses/$uid',
            'users/u_ayse/friends/$uid',
            'users/u_mehmet/friends/$uid',
          ])
            if ((await db.doc(path).get()).exists) path,
          for (final d in (await db
                  .collection('meetups')
                  .where('ownerId', isEqualTo: uid)
                  .get())
              .docs)
            'meetups/${d.id} (sahibi)',
          for (final d in (await db
                  .collection('meetups')
                  .where('invitees', arrayContains: uid)
                  .get())
              .docs)
            'meetups/${d.id} (davetli)',
          for (final d in (await db.collection('users/$uid/friends').get()).docs)
            'users/$uid/friends/${d.id}',
        ];
        checks.check('hesap silme: verileri kalmadı', left.isEmpty, left.join(', '));
      });

      // ------------------------------------------------------------- rapor
      debugPrint(
        'E2E_SUMMARY: ${checks.passed.length} passed, '
        '${checks.failures.length} failed',
      );
      for (final f in checks.failures) {
        debugPrint('E2E_SUMMARY_FAIL: $f');
      }
      expect(checks.failures, isEmpty, reason: checks.failures.join('\n'));
    },
    timeout: const Timeout(Duration(minutes: 12)),
  );
}
