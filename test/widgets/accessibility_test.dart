// Erişilebilirlik taraması (GELISTIRME_PLANI §6, DECISIONS D57): her ekran ve
// alt sayfa telefon boyutunda (411×914 dp), normal ve %200 yazıyla açılır.
// - Taşma ya da başka bir hata olmamalı.
// - Dokunma hedefleri en az 48×48 dp, her düğmenin ekran okuyucu etiketi var.
// - Normal yazıda metin kontrastı yeterli (WCAG AA); açık ve koyu temada (D77).
// Test yazı tipi her harfi tam kare çizdiği için gerçek yazı tipinden geniştir:
// burada sığan bir satır telefonda da sığar.
import 'package:arkada_takip/app.dart' show buildTheme;
import 'package:arkada_takip/core/auth/auth_service.dart';
import 'package:arkada_takip/core/geo/geo.dart';
import 'package:arkada_takip/core/location/location_source.dart';
import 'package:arkada_takip/core/location/upload_policy.dart';
import 'package:arkada_takip/core/places/place.dart';
import 'package:arkada_takip/features/auth/login_screen.dart';
import 'package:arkada_takip/features/auth/profile_setup_screen.dart';
import 'package:arkada_takip/features/friends/friend_sheet.dart';
import 'package:arkada_takip/features/friends/friends_screen.dart';
import 'package:arkada_takip/features/friends/invite_sheet.dart';
import 'package:arkada_takip/features/legal/consent_screen.dart';
import 'package:arkada_takip/features/legal/privacy_policy_screen.dart';
import 'package:arkada_takip/features/map/home_map_screen.dart';
import 'package:arkada_takip/features/meetups/create_meetup_sheet.dart';
import 'package:arkada_takip/features/meetups/meetup_detail_screen.dart';
import 'package:arkada_takip/features/meetups/meetups_screen.dart';
import 'package:arkada_takip/features/navigation/navigation_screen.dart';
import 'package:arkada_takip/features/places/place_search_screen.dart';
import 'package:arkada_takip/features/places/place_sheet.dart';
import 'package:arkada_takip/features/safety/blocked_users_screen.dart';
import 'package:arkada_takip/features/settings/settings_screen.dart';
import 'package:arkada_takip/features/settings/visibility_screen.dart';
import 'package:arkada_takip/features/status/status_sheet.dart';
import 'package:arkada_takip/state/providers.dart';
import 'package:arkada_takip/state/viewer_watch.dart';
import 'package:cloud_firestore/cloud_firestore.dart' show Timestamp;
import 'package:flutter/foundation.dart';
import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart' show rootBundle;
import 'package:flutter_test/flutter_test.dart';
import 'package:maplibre_gl/maplibre_gl.dart' hide LocationSource;

import 'helpers.dart';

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

/// Harita yerine düz bir renk: testte yerel harita görünümü yok; burada yalnız
/// haritanın üstündeki düğmeler ve paneller denetlenir.
class _NoMap extends MapLibreMethodChannel {
  @override
  Widget buildView(
    Map<String, dynamic> creationParams,
    OnPlatformViewCreatedCallback onPlatformViewCreated,
    Set<Factory<OneSequenceGestureRecognizer>>? gestureRecognizers,
  ) =>
      const ColoredBox(color: Color(0xFFEDE7F6));

  // Görünüm hiç oluşmadığı için kanal da yok; kapatacak bir şey yok.
  @override
  // ignore: must_call_super
  void dispose() {}
}

const _kadikoy = GeoPoint(40.9905, 29.0290);
const _mcd = Place(
  name: "McDonald's Bahariye Caddesi Şubesi",
  point: GeoPoint(40.9925, 29.0320),
  category: 'fast_food',
  address: 'Bahariye Cd. 12, Kadıköy, İstanbul',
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
  'konumumu kimler görüyor': (true, () => const VisibilityScreen()),
  // Yeni izleyici şeridi ve "Yeni" etiketi (D71).
  'harita (yeni izleyici)': (true, () => const HomeMapScreen()),
  'konumumu kimler görüyor (yeni izleyici)': (
    true,
    () => const VisibilityScreen(highlight: {'u_ayse', 'u_selin'}),
  ),
  'ayarlar': (true, () => const SettingsScreen()),
  'engellenenler': (true, () => const BlockedUsersScreen()),
  'buluşmalar': (true, () => const MeetupsScreen()),
  'buluşma ayrıntısı': (true, () => const MeetupDetailScreen(meetupId: 'm_kahve')),
  // Yarış modu: madalyalı sıralama, varış saatleri, güvenlik notu (D67).
  'buluşma ayrıntısı (yarış)': (true, () => const MeetupDetailScreen(meetupId: 'r1')),
  'buluşma oluştur': (true, () => const Scaffold(body: CreateMeetupSheet(point: _kadikoy))),
  'yer arama': (
    true,
    () => const PlaceSearchScreen(near: _kadikoy, mapCenter: GeoPoint(41.043, 29.005)),
  ),
  'yer kartı': (true, () => const Scaffold(body: PlaceSheet(place: _mcd))),
  'durum': (true, () => const Scaffold(body: StatusSheet())),
};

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
        final previousMap = MapLibrePlatform.createInstance;
        MapLibrePlatform.createInstance = _NoMap.new;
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
        if (name == 'harita (yeni izleyici)') {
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
        if (name.contains('ilk açılış')) expect(find.text('🌙'), findsOneWidget);
        if (name == 'harita (yeni izleyici)') {
          expect(find.byKey(const Key('viewer-notice-new')), findsOneWidget);
        }
        if (name.contains('kimler görüyor (yeni')) {
          expect(find.byKey(const Key('viewer-new-u_ayse')), findsOneWidget);
        }
        if (name.contains('Müsaitim')) expect(find.byKey(const Key('reply-coming')), findsOneWidget);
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
