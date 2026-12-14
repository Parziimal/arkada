// Erişilebilirlik taraması (GELISTIRME_PLANI §6, DECISIONS D57): her ekran ve
// alt sayfa telefon boyutunda (411×914 dp), normal ve %200 yazıyla açılır.
// - Taşma ya da başka bir hata olmamalı.
// - Dokunma hedefleri en az 48×48 dp, her düğmenin ekran okuyucu etiketi var.
// - Normal yazıda metin kontrastı yeterli (WCAG AA); açık ve koyu temada (D77).
// - Ekran okuyucunun "düğme" dediği her şeyde çift dokunma çalışır (D106).
// Test yazı tipi her harfi tam kare çizdiği için gerçek yazı tipinden geniştir:
// burada sığan bir satır telefonda da sığar.
import 'dart:ui' show SemanticsAction, Tristate;

import 'package:arkada/app.dart' show buildTheme;
import 'package:arkada/core/auth/auth_service.dart';
import 'package:arkada/core/device/battery_optimization.dart';
import 'package:arkada/core/geo/geo.dart';
import 'package:arkada/core/location/day_history.dart';
import 'package:arkada/core/location/location_source.dart';
import 'package:arkada/core/location/upload_policy.dart';
import 'package:arkada/core/places/place.dart';
import 'package:arkada/data/models/friend_circle.dart';
import 'package:arkada/features/auth/login_screen.dart';
import 'package:arkada/features/auth/profile_setup_screen.dart';
import 'package:arkada/features/friends/circles_screen.dart';
import 'package:arkada/features/friends/friend_sheet.dart';
import 'package:arkada/features/friends/friends_screen.dart';
import 'package:arkada/features/friends/invite_sheet.dart';
import 'package:arkada/features/chat/direct_chat_screen.dart';
import 'package:arkada/features/legal/consent_screen.dart';
import 'package:arkada/features/legal/privacy_policy_screen.dart';
import 'package:arkada/features/map/cluster_sheet.dart';
import 'package:arkada/features/map/home_map_screen.dart';
import 'package:arkada/features/meetups/create_meetup_sheet.dart';
import 'package:arkada/features/meetups/meetup_chat_screen.dart';
import 'package:arkada/features/meetups/meetup_detail_screen.dart';
import 'package:arkada/features/meetups/meetups_screen.dart';
import 'package:arkada/features/navigation/navigation_screen.dart';
import 'package:arkada/features/onboarding/intro_screen.dart';
import 'package:arkada/features/places/place_search_screen.dart';
import 'package:arkada/features/places/place_sheet.dart';
import 'package:arkada/features/safety/blocked_users_screen.dart';
import 'package:arkada/features/settings/day_history_screen.dart';
import 'package:arkada/features/settings/places_screen.dart';
import 'package:arkada/features/settings/reauth_screen.dart';
import 'package:arkada/features/settings/settings_screen.dart';
import 'package:arkada/features/settings/visibility_screen.dart';
import 'package:arkada/features/sharing/battery_guide.dart';
import 'package:arkada/features/sharing/ghost_duration.dart';
import 'package:arkada/features/status/status_audience_screen.dart';
import 'package:arkada/features/status/status_sheet.dart';
import 'package:arkada/state/circles.dart';
import 'package:arkada/state/day_history.dart';
import 'package:arkada/state/providers.dart';
import 'package:arkada/state/viewer_watch.dart';
import 'package:cloud_firestore/cloud_firestore.dart' show Timestamp;
import 'package:material_ui/material_ui.dart';
import 'package:flutter/semantics.dart' show SemanticsNode;
import 'package:flutter/services.dart' show rootBundle;
import 'package:flutter_test/flutter_test.dart';
import 'package:maplibre_gl/maplibre_gl.dart' hide LocationSource;

import 'helpers.dart';
import 'fake_map_platform.dart';

/// Konum izni verilmiş, konum akışı sessiz.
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

const _kadikoy = GeoPoint(40.9905, 29.0290);
const _mcd = Place(
  name: "McDonald's Bahariye Caddesi Şubesi",
  point: GeoPoint(40.9925, 29.0320),
  category: 'fast_food',
  address: 'Bahariye Cd. 12, Kadıköy, İstanbul',
  // Demo arama: açılış saati satırı da görünür (D120).
  osmRef: 'N1',
);

/// Konum izni kalıcı olarak reddedilmiş (boş durum taraması için).
class _DeniedLocation extends _QuietLocation {
  @override
  Future<LocationAccess> checkAccess() async => LocationAccess.deniedForever;
  @override
  Future<LocationAccess> requestAccess({bool background = false}) async =>
      LocationAccess.deniedForever;
}

/// Boş ve hata durumları (D64): arkadaşsız, konum izni kapalı, çevrimdışı.
bool _isEmptyState(String name) => name.contains('(boş');

/// (oturum açık mı, ekran)
final _screens = <String, (bool, Widget Function())>{
  'harita': (true, () => const HomeMapScreen()),
  // İlk açılışta haritanın üstünde "her zaman" izni açıklaması çıkar. Önceden
  // "harita" kaydı yalnızca bu pencereyi tarıyordu; pencere altındaki
  // düğmeler ekran okuyucudan gizli olduğu için ölçülmüyordu (D64).
  'harita (ilk açılış izni)': (true, () => const HomeMapScreen()),
  'harita (boş: arkadaşsız, izinsiz, çevrimdışı)': (true, () => const HomeMapScreen()),
  'navigasyon (arkadaş)': (true, () => const NavigationScreen.friend(uid: 'u_ayse')),
  'navigasyon (yer)': (true, () => const NavigationScreen.place(place: _mcd)),
  // Gece harita teması: denetimler koyu, pastel şeritler koyu mürekkep (D88).
  'harita (gece teması)': (true, () => const HomeMapScreen()),
  'harita (gece teması, yeni izleyici)': (true, () => const HomeMapScreen()),
  'navigasyon (gece teması)': (true, () => const NavigationScreen.friend(uid: 'u_ayse')),
  // Ekran okuyucu açıkken haritada "en yakın arkadaş · listeyi aç" şeridi (D92).
  'harita (ekran okuyucu)': (true, () => const HomeMapScreen()),
  'harita (gece teması, ekran okuyucu)': (true, () => const HomeMapScreen()),
  // Karşılama (D85): çizimler sürekli oynar; pumpAndSettle bitsin diye
  // "hareketi azalt" açık.
  for (var p = 0; p < IntroScreen.pageCount; p++)
    'karşılama ${p + 1}': (false, () => _StillMotion(IntroScreen(initialPage: p))),
  'giriş': (false, () => const LoginScreen()),
  'profil kurulumu': (
    false,
    () => const ProfileSetupScreen(
      authUser: AuthUser(uid: 'u_new', email: 'yeni.kullanici@example.com'),
    ),
  ),
  'açık rıza': (true, () => const ConsentScreen()),
  'gizlilik politikası': (false, () => const PrivacyPolicyScreen()),
  'kullanım koşulları': (false, () => const TermsScreen()),
  'arkadaşlar': (true, () => const FriendsScreen()),
  'arkadaşlar (boş)': (true, () => const FriendsScreen()),
  'arkadaş ekle': (true, () => const Scaffold(body: AddFriendSheet())),
  'davet bağlantısı': (true, () => const Scaffold(body: InviteSheet())),
  'arkadaş kartı': (true, () => const Scaffold(body: FriendSheet(uid: 'u_ayse'))),
  // Mehmet "🙋 Müsaitim": "Geliyorum 👋" düğmesi (D65).
  'arkadaş kartı (Müsaitim)': (true, () => const Scaffold(body: FriendSheet(uid: 'u_mehmet'))),
  // Zeynep "📖 Okuyorum": "Ben de 📖" düğmesi (D118).
  'arkadaş kartı (Ben de)': (true, () => const Scaffold(body: FriendSheet(uid: 'u_zeynep'))),
  'konumumu kimler görüyor': (true, () => const VisibilityScreen()),
  // Yeni izleyici şeridi ve "Yeni" etiketi (D71).
  'harita (yeni izleyici)': (true, () => const HomeMapScreen()),
  'konumumu kimler görüyor (yeni izleyici)': (
    true,
    () => const VisibilityScreen(highlight: {'u_ayse', 'u_selin'}),
  ),
  'ayarlar': (true, () => const SettingsScreen()),
  'engellenenler': (true, () => const BlockedUsersScreen()),
  // Ev / iş / okul (D111).
  'yerlerim': (true, () => const PlacesScreen()),
  // Günün rotası yalnız telefonda (D115): kapalıyken ve rota çizimiyle.
  'bugün (kapalı)': (true, () => const DayHistoryScreen()),
  'bugün (rota)': (true, () => const DayHistoryScreen()),
  'buluşmalar': (true, () => const MeetupsScreen()),
  'buluşma ayrıntısı': (true, () => const MeetupDetailScreen(meetupId: 'm_kahve')),
  // Demo verisinde iki mesaj, hazır yanıtlar ve yazma alanı (D122).
  'buluşma sohbeti': (true, () => const MeetupChatScreen(meetupId: 'm_kahve')),
  // Birebir sohbet (D130): başlıkta avatar ve ad, iki mesaj, hazır yanıtlar.
  'birebir sohbet': (true, () => const DirectChatScreen(peer: 'u_ayse')),
  // Yarış modu: madalyalı sıralama, varış saatleri, güvenlik notu (D67).
  'buluşma ayrıntısı (yarış)': (true, () => const MeetupDetailScreen(meetupId: 'r1')),
  'buluşma oluştur': (true, () => const Scaffold(body: CreateMeetupSheet(point: _kadikoy))),
  'yer arama': (
    true,
    () => const PlaceSearchScreen(near: _kadikoy, mapCenter: GeoPoint(41.043, 29.005)),
  ),
  'yer kartı': (true, () => const Scaffold(body: PlaceSheet(place: _mcd))),
  'durum': (true, () => const Scaffold(body: StatusSheet())),
  // Pil tasarrufu adımları (D131): genel yol, Samsung'a özel yol, düğme.
  'pil rehberi': (
    true,
    () => const Scaffold(body: BatteryGuideSheet(vendor: PhoneVendor.samsung)),
  ),
  // Süreli hayalet mod (D134): dört seçenek ve not.
  'hayalet süresi': (true, () => const Scaffold(body: GhostDurationSheet())),
  // Hesap silmeden önce kimlik doğrulama (D135).
  'kimlik doğrulama': (true, () => const ReauthScreen()),
  // Durumumu kimler görsün (D136).
  'durum görünürlüğü': (true, () => const StatusAudienceScreen()),
  // Çemberler (D124): liste, bir çember, çipli arkadaş listesi.
  'çemberler': (true, () => const CirclesScreen()),
  'çember': (true, () => const CircleScreen(id: 'c1')),
  'arkadaşlar (çember)': (true, () => const FriendsScreen()),
  // Aynı yerdeki arkadaşların listesi (D123).
  'aynı yerdekiler': (
    true,
    () => const Scaffold(body: ClusterSheet(uids: ['u_ayse', 'u_mehmet', 'u_zeynep'])),
  ),
};

class _StillMotion extends StatelessWidget {
  const _StillMotion(this.child);

  final Widget child;

  @override
  Widget build(BuildContext context) => MediaQuery(
        data: MediaQuery.of(context).copyWith(disableAnimations: true),
        child: child,
      );
}

void main() {
  // Dosya okumaları önbellekte Future olarak tutulur; önceki testin sahte
  // zamanında tamamlanmış bir Future'ı beklemek sonraki testte hiç bitmiyor.
  setUp(rootBundle.clear);

  // Koyu tema (D77) normal yazıyla: kontrast ve taşma; dokunma hedefleri temadan
  // bağımsız.
  for (final (scale, dark) in [(1.0, false), (2.0, false), (1.0, true)]) {
    for (final MapEntry(key: name, value: (signedIn, build)) in _screens.entries) {
      testWidgets('erişilebilirlik: $name, yazı ×$scale${dark ? ', koyu tema' : ''}', (tester) async {
        tester.view.physicalSize = const Size(1080, 2400);
        tester.view.devicePixelRatio = 2.625;
        tester.platformDispatcher.textScaleFactorTestValue = scale;
        addTearDown(tester.view.reset);
        addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
        if (name.contains('ekran okuyucu')) {
          tester.platformDispatcher.accessibilityFeaturesTestValue =
              const FakeAccessibilityFeatures(accessibleNavigation: true);
          addTearDown(tester.platformDispatcher.clearAccessibilityFeaturesTestValue);
        }
        final previousMap = MapLibrePlatform.createInstance;
        MapLibrePlatform.createInstance = FakeMapPlatform.new;
        addTearDown(() => MapLibrePlatform.createInstance = previousMap);

        final env = await TestEnv.create();
        final empty = _isEmptyState(name);
        if (!name.contains('ilk açılış')) await env.prefs.setBool('onboardingDone', true);
        if (empty) {
          for (final d in (await env.db.collection('users/u_demo/friends').get()).docs) {
            await d.reference.delete();
          }
        }
        if (name.contains('yarış')) await seedRaceMeetup(env);
        if (name.contains('gece teması')) await env.prefs.setString('mapTheme', 'night');
        if (name == 'bugün (rota)') await _seedDayHistory(env);
        if (name.contains('çember')) {
          await env.prefs.setString(
            MyCircles.keyFor('u_demo'),
            encodeCircles([
              const FriendCircle(
                id: 'c1',
                name: 'Aile',
                emoji: '👪',
                members: {'u_ayse', 'u_zeynep'},
              ),
            ]),
          );
        }
        if (name.contains('yeni izleyici') && build() is HomeMapScreen) {
          final seeded = (await env.db.collection('users/u_demo/friends').get()).docs;
          await env.prefs.setStringList(
            ViewerWatch.knownKey('u_demo'),
            [for (final d in seeded) d.id],
          );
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
        if (signedIn) await env.auth.signInWithEmail('demo@arkada.app', 'demo1234');
        final semantics = tester.ensureSemantics();
        await tester.pumpWidget(env.wrap(
          build(),
          theme: dark ? (_) => buildTheme(Brightness.dark) : null,
          overrides: [
            locationSourceProvider.overrideWithValue(empty ? _DeniedLocation() : _QuietLocation()),
            if (empty) onlineProvider.overrideWith((ref) => Stream.value(false)),
          ],
        ));
        // Dosyadan okunan metinler (gizlilik politikası) gerçek zamanda yüklenir;
        // yüklenene kadar dönen gösterge pumpAndSettle'ı bitirmez. Test takımı
        // yoğunken okuma uzayabildiği için gösterge kaybolana kadar beklenir.
        final spinner = find.byType(CircularProgressIndicator);
        for (var i = 0; i < 40; i++) {
          await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 50)));
          await tester.pump();
          if (spinner.evaluate().isEmpty) break;
        }
        await tester.pumpAndSettle();

        expect(tester.takeException(), isNull, reason: 'taşma ya da hata');
        await expectLater(tester, meetsGuideline(androidTapTargetGuideline));
        await expectLater(tester, meetsGuideline(labeledTapTargetGuideline));
        _expectButtonsTappable(tester);
        if (scale == 1.0) {
          await expectLater(tester, meetsGuideline(textContrastGuideline));
        }
        if (empty && build() is HomeMapScreen) {
          for (final key in ['pill-no-friends', 'pill-location-off', 'pill-offline']) {
            expect(find.byKey(Key(key)), findsOneWidget, reason: key);
          }
        }
        if (empty && build() is FriendsScreen) {
          expect(find.byKey(const Key('friends-empty')), findsOneWidget);
        }
        if (name.contains('ekran okuyucu')) {
          expect(find.byKey(const Key('pill-nearby-list')), findsOneWidget);
        }
        if (name.contains('ilk açılış')) expect(find.text('🌙'), findsOneWidget);
        if (name.contains('yeni izleyici') && build() is HomeMapScreen) {
          expect(find.byKey(const Key('viewer-notice-new')), findsOneWidget);
        }
        if (name.contains('gece teması')) {
          // Denetimler haritanın koyuluğunu izliyor (D88).
          final screen = find.byType(Scaffold);
          expect(Theme.of(tester.element(screen.first)).brightness, Brightness.dark);
        }
        if (name.contains('kimler görüyor (yeni')) {
          expect(find.byKey(const Key('viewer-new-u_ayse')), findsOneWidget);
        }
        if (name.contains('Müsaitim')) expect(find.byKey(const Key('reply-coming')), findsOneWidget);
        if (name.contains('Ben de')) expect(find.byKey(const Key('reply-metoo')), findsOneWidget);
        if (name == 'yer kartı') expect(find.byKey(const Key('place-hours')), findsOneWidget);
        if (name == 'buluşma sohbeti') expect(find.text('Yoldayım 🚶'), findsOneWidget);
        if (name == 'çember') expect(find.byKey(const Key('circle-share')), findsOneWidget);
        if (name == 'arkadaşlar (çember)') expect(find.byKey(const Key('circle-chip-c1')), findsOneWidget);
        if (name == 'aynı yerdekiler') expect(find.byKey(const Key('cluster-u_zeynep')), findsOneWidget);
        // Önceden bu kayıt yalnız hata durumunu tarıyordu (profil yüklenmeden); asıl
        // ekranın, QR kodun ölçüldüğünden emin ol (D66).
        if (name == 'davet bağlantısı') expect(find.byKey(const Key('invite-qr')), findsOneWidget);
        semantics.dispose();
        // İzin reddi bildirimi (SnackBar) zamanlayıcısı bitsin.
        if (empty) await tester.pump(const Duration(seconds: 10));
      });
    }
  }
}

/// Ekran okuyucunun "düğme" dediği her etkin öğenin dokunma eylemi olmalı.
/// `Semantics(excludeSemantics: true)` alttaki InkWell'in eylemini de
/// dışlıyordu: TalkBack "Arkadaşlar, düğme" diyor ama çift dokunma bir şey
/// yapmıyordu (D106).
void _expectButtonsTappable(WidgetTester tester) {
  final missing = <String>[];
  void visit(SemanticsNode node) {
    final d = node.getSemanticsData();
    final disabled = d.flagsCollection.isEnabled == Tristate.isFalse;
    if (d.flagsCollection.isButton && !disabled && !node.isInvisible && !d.hasAction(SemanticsAction.tap)) {
      missing.add('"${d.label}"');
    }
    node.visitChildren((c) {
      visit(c);
      return true;
    });
  }

  for (final view in tester.binding.renderViews) {
    final root = view.owner?.semanticsOwner?.rootSemanticsNode;
    if (root != null) visit(root);
  }
  expect(missing, isEmpty, reason: 'dokunma eylemi olmayan düğmeler');
}

/// Bugün: evde bir saat, 1 km yürüyüş, kafede yarım saat (D115).
Future<void> _seedDayHistory(TestEnv env) async {
  final n = DateTime.now();
  final t0 = DateTime(n.year, n.month, n.day, 8);
  const home = GeoPoint(40.9876, 29.0287);
  final cafe = offsetMeters(home, 600, 800);
  await env.prefs.setBool(DayHistoryNotifier.onKey('u_demo'), true);
  await env.prefs.setString(DayHistoryNotifier.dayPrefix('u_demo') + DayHistory.dayKey(t0), DayHistory.encode([
    TrackPoint(t0, home),
    TrackPoint(t0.add(const Duration(hours: 1)), offsetMeters(home, 10, 10)),
    for (var i = 1; i <= 20; i++)
      TrackPoint(t0.add(Duration(hours: 1, minutes: i)), offsetMeters(home, 30.0 * i, 40.0 * i)),
    TrackPoint(t0.add(const Duration(hours: 1, minutes: 50)), cafe),
  ]));
}
