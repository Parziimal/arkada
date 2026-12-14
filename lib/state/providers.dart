import 'package:flutter/foundation.dart' show immutable, listEquals;
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../core/async/settled_online.dart';
import '../core/auth/auth_service.dart';
import '../core/backend/backend.dart';
import '../core/config/app_config.dart';
import '../core/device/battery.dart';
import '../core/device/battery_optimization.dart';
import '../core/device/speech.dart';
import '../core/location/location_source.dart';
import '../core/location/notification_permission.dart';
import '../core/map_style/map_style.dart';
import '../core/places/opening_hours_service.dart';
import '../core/places/place_search_service.dart';
import '../core/routing/fallback_route_service.dart';
import '../core/routing/route_service.dart';
import '../data/models/app_user.dart';
import '../data/models/friendship.dart';
import '../data/models/meetup.dart';
import '../data/models/poke.dart';
import '../data/models/user_location.dart';
import '../data/models/status_reply.dart';
import '../data/models/user_status.dart';
import '../data/models/chat_message.dart';
import '../data/repositories/account_repository.dart';
import '../data/repositories/chat_repository.dart';
import '../data/repositories/data_export_repository.dart';
import '../data/repositories/consent_repository.dart';
import '../data/repositories/direct_chat_repository.dart';
import '../data/repositories/friend_repository.dart';
import '../data/repositories/invite_repository.dart';
import '../data/repositories/location_repository.dart';
import '../data/repositories/meetup_repository.dart';
import '../data/repositories/poke_repository.dart';
import '../data/repositories/safety_repository.dart';
import '../data/repositories/status_repository.dart';
import '../data/repositories/user_repository.dart';
import 'app_lifecycle.dart';
import 'map_theme_provider.dart';
import 'settings_controller.dart';

/// main() içinde override edilir.
final backendProvider = Provider<Backend>((ref) => throw UnimplementedError());

final sharedPrefsProvider =
    Provider<SharedPreferences>((ref) => throw UnimplementedError());

final configProvider = Provider<AppConfig>((ref) => ref.watch(backendProvider).config);

final authServiceProvider = Provider<AuthService>((ref) => ref.watch(backendProvider).auth);

final locationSourceProvider =
    Provider<LocationSource>((ref) => const GeolocatorLocationSource());

/// Pil durumu (D116; testlerde sahtesiyle değiştirilir).
final batterySourceProvider = Provider<BatterySource>((ref) => PlusBatterySource());

/// Android pil kısıtlaması (D131; testlerde sahtesiyle değiştirilir).
final batteryOptimizationProvider =
    Provider<BatteryOptimization>((ref) => const ChannelBatteryOptimization());

/// Ayarlar açıkken okunur; sistem ayarından dönünce yenilenir.
final batteryStatusProvider = FutureProvider.autoDispose<BatteryStatus>(
  (ref) => ref.watch(batteryOptimizationProvider).status(),
);

/// Sesli yönlendirme (D117; testlerde sahtesiyle değiştirilir).
final speakerProvider = Provider<Speaker>((ref) => const ChannelSpeaker());

/// Bildirim izni isteği (testlerde sahtesiyle değiştirilir).
final notificationPermissionProvider =
    Provider<Future<bool> Function()>((ref) => requestNotificationPermission);

final authStateProvider = StreamProvider<AuthUser?>(
  (ref) => ref.watch(authServiceProvider).authStateChanges(),
);

/// Oturum açık kullanıcının uid'i (yoksa null).
final currentUidProvider = Provider<String?>(
  (ref) => ref.watch(authStateProvider).value?.uid,
);

/// Bu derlemenin numarası: mağaza derlemesi `--dart-define=APP_BUILD` ile
/// verir (D69). 0 = bilinmiyor (geliştirme, demo, CI derlemesi): zorunlu
/// güncelleme hiç denetlenmez.
final appBuildProvider = Provider<int>((ref) => const int.fromEnvironment('APP_BUILD'));

/// Herkesin okuyabildiği `config/app` belgesi (D69). Yalnız konsoldan yazılır.
class RemoteAppConfig {
  const RemoteAppConfig({this.minBuild, this.storeUrl});

  /// Bunun altındaki derlemeler güncellenmeden kullanılamaz.
  final int? minBuild;

  /// "Mağazada güncelle" adresi (yoksa Android'de Play sayfası).
  final String? storeUrl;
}

final remoteAppConfigProvider = StreamProvider<RemoteAppConfig>((ref) {
  if (ref.watch(appBuildProvider) <= 0) return Stream.value(const RemoteAppConfig());
  return ref
      .watch(backendProvider)
      .db
      .doc('config/app')
      .snapshots()
      .map((s) {
        final d = s.data() ?? const <String, dynamic>{};
        final url = d['storeUrl'];
        return RemoteAppConfig(
          minBuild: (d['minBuild'] as num?)?.toInt(),
          storeUrl: url is String && url.startsWith('https://') ? url : null,
        );
      })
      // Okunamazsa (çevrimdışı, kural hatası) engellenmez.
      .handleError((Object _) {});
});

/// Bu sürüm artık desteklenmiyor mu? Bilinmiyorsa (çevrimdışı ilk açılış,
/// geliştirme derlemesi) hayır.
final updateRequiredProvider = Provider<bool>((ref) {
  final build = ref.watch(appBuildProvider);
  final min = ref.watch(remoteAppConfigProvider).value?.minBuild;
  return build > 0 && min != null && build < min;
});

final userRepoProvider =
    Provider((ref) => UserRepository(ref.watch(backendProvider).db));
final friendRepoProvider =
    Provider((ref) => FriendRepository(ref.watch(backendProvider).db));
final locationRepoProvider =
    Provider((ref) => LocationRepository(ref.watch(backendProvider).db));
final meetupRepoProvider =
    Provider((ref) => MeetupRepository(ref.watch(backendProvider).db));
final chatRepoProvider =
    Provider((ref) => ChatRepository(ref.watch(backendProvider).db));
final directChatRepoProvider =
    Provider((ref) => DirectChatRepository(ref.watch(backendProvider).db));
final accountRepoProvider =
    Provider((ref) => AccountRepository(ref.watch(backendProvider).db));
final dataExportRepoProvider =
    Provider((ref) => DataExportRepository(ref.watch(backendProvider).db));
final safetyRepoProvider =
    Provider((ref) => SafetyRepository(ref.watch(backendProvider).db));
final statusRepoProvider =
    Provider((ref) => StatusRepository(ref.watch(backendProvider).db));
final inviteRepoProvider =
    Provider((ref) => InviteRepository(ref.watch(backendProvider).db));
final pokeRepoProvider =
    Provider((ref) => PokeRepository(ref.watch(backendProvider).db));

/// Davet bağlantılarının alan adı (D63): Firebase Hosting, `<proje>.web.app`.
/// Bağlantı uygulamayı açar (Android App Links); uygulama yoksa oradaki
/// sayfa indirme bağlantısı gösterir. Demo/emulator modunda gerçek bir site
/// yok: yer tutucu ad (bağlantı yine uygulama içinde çalışır).
final inviteHostProvider = Provider<String>((ref) {
  final project = ref.watch(backendProvider).config.firebaseProjectId.trim();
  return project.isEmpty ? 'arkada-demo.web.app' : '$project.web.app';
});

/// Açılan ama henüz işlenmemiş davet kodu (D63). Bağlantı giriş yapılmadan
/// gelirse giriş ve rıza bitince ana ekran onu işler.
class PendingInvite extends Notifier<String?> {
  @override
  String? build() => null;

  void open(String code) => state = code;

  /// Kodu alır ve temizler (aynı davet iki kez sorulmasın).
  String? take() {
    final code = state;
    state = null;
    return code;
  }
}

final pendingInviteProvider = NotifierProvider<PendingInvite, String?>(PendingInvite.new);

/// Engellediğim kişilerin uid'leri (D43).
final blockedUidsProvider = StreamProvider<Set<String>>((ref) {
  final uid = ref.watch(currentUidProvider);
  if (uid == null) return Stream.value(const {});
  return ref.watch(safetyRepoProvider).watchBlocked(uid);
});

final consentRepoProvider =
    Provider((ref) => ConsentRepository(ref.watch(backendProvider).db));

/// Oturumdaki kişinin onayladığı rıza sürümü (yoksa null). DECISIONS D42.
final consentVersionProvider = StreamProvider<int?>((ref) {
  final uid = ref.watch(currentUidProvider);
  if (uid == null) return Stream.value(null);
  return ref.watch(consentRepoProvider).watchAcceptedVersion(uid);
});

/// Profil oluştuktan sonra arkadaş bulma kayıtlarını (`lookup/`) bir kez
/// yazar: (uid, e-posta, telefon, e-posta doğrulandı mı). DECISIONS D37.
final lookupSyncProvider =
    FutureProvider.family<void, (String, String?, String?, bool)>((ref, k) {
  final (uid, email, phone, verified) = k;
  return ref.read(userRepoProvider).ensureLookups(
        AuthUser(uid: uid, email: email, phone: phone, emailVerified: verified),
      );
});

final routeServiceProvider = Provider<RouteService>((ref) {
  final lang = ref.watch(settingsProvider).localeCode;
  return createRouteService(ref.watch(configProvider), language: lang);
});

final placeSearchProvider = Provider<PlaceSearchService>((ref) {
  final config = ref.watch(configProvider);
  final ors = config.hasOrsKey ? OrsPlaceSearch(apiKey: config.orsApiKey) : null;
  return switch (config.placeSearch.toLowerCase()) {
    'demo' => const DemoPlaceSearch(),
    'ors' when ors != null => FallbackPlaceSearch(ors, PhotonPlaceSearch()),
    _ => ors == null ? PhotonPlaceSearch() : FallbackPlaceSearch(PhotonPlaceSearch(), ors),
  };
});

/// Yer kartındaki açılış saatleri (D120): demo aramada sabit, yoksa Overpass.
final openingHoursServiceProvider = Provider<OpeningHoursService>((ref) =>
    ref.watch(configProvider).placeSearch.toLowerCase() == 'demo'
        ? const DemoOpeningHours()
        : OverpassOpeningHours());

/// Yerin `opening_hours` değeri; kart kapanınca bırakılır (başarılı yanıtı
/// servis saklar).
final placeHoursProvider = FutureProvider.autoDispose.family<String?, String>(
    (ref, osmRef) => ref.watch(openingHoursServiceProvider).fetch(osmRef));

/// Haritanın stil JSON'u: karo kaynağı + şu anki harita teması (D87).
final mapStyleProvider = Provider<String>((ref) {
  final source = TileSource.fromConfig(ref.watch(configProvider).tileSource);
  final theme = ref.watch(effectiveMapThemeProvider);
  return MapStyleBuilder(source: source, palette: MapPalette.of(theme)).buildJson();
});

final myProfileProvider = StreamProvider<AppUser?>((ref) {
  final uid = ref.watch(currentUidProvider);
  if (uid == null) return Stream.value(null);
  return ref.watch(userRepoProvider).watchUser(uid);
});

/// Başkasının profili. Uygulama arka plandayken dinlenmez (pil, D59).
final userProfileProvider = StreamProvider.family<AppUser?, String>(
  (ref, uid) => whileVisible(ref, () => ref.watch(userRepoProvider).watchUser(uid)),
);

/// Benim arkadaşlık belgelerim (shareLocation = benim onlarla paylaşımım).
final friendsProvider = StreamProvider<List<Friendship>>((ref) {
  final uid = ref.watch(currentUidProvider);
  if (uid == null) return Stream.value(const []);
  return ref.watch(friendRepoProvider).watchFriends(uid);
});

/// Arkadaşın konumunu benimle nasıl paylaştığı (onun tarafındaki arkadaşlık
/// belgesi): kapalı, tam ya da yalnız semt (D110).
enum ShareMode { off, exact, approx }

final friendShareModeProvider = StreamProvider.family<ShareMode, String>((ref, uid) {
  final me = ref.watch(currentUidProvider);
  if (me == null) return Stream.value(ShareMode.off);
  return whileVisible(
    ref,
    () => ref
        .watch(friendRepoProvider)
        .watchFriendSide(me, uid)
        .map((f) => switch (f) {
              Friendship(shareLocation: true, approx: true) => ShareMode.approx,
              Friendship(shareLocation: true) => ShareMode.exact,
              _ => ShareMode.off,
            })
        .handleError((Object _) {}),
  );
});

/// Arkadaş durumunu bana gösteriyor mu (onun tarafındaki belge, D136):
/// konumunu paylaşıyor ve "durumumu görmesin" dememiş. Değişince durum
/// dinlemesi yeniden kurulur (kural reddi dinlemeyi kapatır).
final friendShowsStatusProvider = StreamProvider.family<bool, String>((ref, uid) {
  final me = ref.watch(currentUidProvider);
  if (me == null) return Stream.value(false);
  return whileVisible(
    ref,
    () => ref
        .watch(friendRepoProvider)
        .watchFriendSide(me, uid)
        .map((f) => f?.seesStatus ?? false)
        .handleError((Object _) {}),
  );
});

final friendLocationProvider = StreamProvider.family<UserLocation?, String>((ref, uid) {
  // Yalnız değer değişince yeniden kur (arka plan/ön plan geçişindeki
  // "yükleniyor" ara hali dinlemeyi boşuna kapatıp açmasın).
  final mode = ref.watch(friendShareModeProvider(uid).select((s) => s.value ?? ShareMode.off));
  final repo = ref.watch(locationRepoProvider);
  return switch (mode) {
    ShareMode.off => Stream.value(null),
    ShareMode.exact => whileVisible(ref, () => repo.watch(uid)),
    // Yalnız semt: kurallar tam konumu zaten okutmaz (D110).
    ShareMode.approx => whileVisible(ref, () => repo.watchApprox(uid)),
  };
});

/// Bir kişinin "ne yapıyorum" durumu (D53), süresi dolmuşsa null. Kendi
/// durumum her zaman dinlenir; arkadaşınki yalnız konumunu benimle
/// paylaşıyor ve durumunu benden gizlememişse (kurallar da aynı koşulla
/// okumaya izin verir, D136).
final statusProvider = StreamProvider.family<UserStatus?, String>((ref, uid) {
  final me = ref.watch(currentUidProvider);
  if (me == null) return Stream.value(null);
  if (uid != me) {
    final shows = ref.watch(friendShowsStatusProvider(uid).select((s) => s.value ?? false));
    if (!shows) return Stream.value(null);
  }
  return whileVisible(ref, () => ref.watch(statusRepoProvider).watch(uid));
});

final liveStatusProvider = Provider.family<UserStatus?, String>((ref, uid) {
  ref.watch(minuteTickerProvider);
  final s = ref.watch(statusProvider(uid)).value;
  return s != null && s.isActive(DateTime.now()) ? s : null;
});

final myStatusProvider = Provider<UserStatus?>((ref) {
  final uid = ref.watch(currentUidProvider);
  return uid == null ? null : ref.watch(liveStatusProvider(uid));
});

/// Arkadaşın durumuna benim yanıtım: "Geliyorum 👋" (D65) ya da "Ben de" (D118).
final myReplyProvider = StreamProvider.family<StatusReply?, String>((ref, owner) {
  final me = ref.watch(currentUidProvider);
  if (me == null) return Stream.value(null);
  return whileVisible(ref, () => ref.watch(statusRepoProvider).watchReply(owner, me));
});

/// Etkin durumuma gelen yanıtlar, ilk gelen önce: "Müsaitim"e "Geliyorum"
/// (D65), öbürlerine "Ben de" (D118). Durumum yoksa ya da yanıt alamayan bir
/// durumsa dinlenmez; eski durumlara verilmiş ve türü uymayan yanıtlar
/// sayılmaz.
final repliesToMeProvider = StreamProvider<List<StatusReply>>((ref) {
  final me = ref.watch(currentUidProvider);
  final key = ref.watch(myStatusProvider.select((s) => switch (s) {
        final s? when StatusReply.kindFor(s) != null => (at: s.updatedAt, kind: StatusReply.kindFor(s)),
        _ => null,
      }));
  if (me == null || key == null) return Stream.value(const []);
  return whileVisible(
    ref,
    () => ref.watch(statusRepoProvider).watchReplies(me).map((all) =>
        [for (final r in all) if (r.statusAt == key.at && r.kind == key.kind) r]
          ..sort((a, b) => a.createdAt.compareTo(b.createdAt))),
  );
});

/// Durumuma yanıt veren arkadaşlar. Değer eşitliği var: arkadaş listesi her
/// konum güncellemesinde yenilenir, içerik aynıysa ana ekran yeniden çizilmez.
@immutable
class ReplyingFriends {
  const ReplyingFriends(this.items);

  static const none = ReplyingFriends([]);

  final List<({String uid, String name})> items;

  bool get isEmpty => items.isEmpty;
  List<String> get names => [for (final c in items) c.name];

  @override
  bool operator ==(Object other) => other is ReplyingFriends && listEquals(other.items, items);

  @override
  int get hashCode => Object.hashAll(items);
}

/// Yanıt verenlerin adları; arkadaşım olmayanlar (silinmiş, engellenmiş) sayılmaz.
final replyingFriendsProvider = Provider<ReplyingFriends>((ref) {
  final replies = ref.watch(repliesToMeProvider).value ?? const [];
  if (replies.isEmpty) return ReplyingFriends.none;
  final names = {for (final f in ref.watch(friendViewsProvider)) f.uid: f.user?.displayName};
  return ReplyingFriends([
    for (final r in replies)
      if (names[r.from] case final name? when name.isNotEmpty) (uid: r.from, name: name),
  ]);
});

/// Bana gelen hızlı tepkiler, "Dürt" (D109). Arka planda dinlenmez (D59).
final pokesToMeProvider = StreamProvider<List<Poke>>((ref) {
  final me = ref.watch(currentUidProvider);
  if (me == null) return Stream.value(const []);
  return whileVisible(ref, () => ref.watch(pokeRepoProvider).watchInbox(me));
});

/// Gösterilmiş son tepkinin zamanı (kişi başına, telefonda). Uygulama
/// kapalıyken gelen tepkiler açılınca bir kez gösterilir, sonra bir daha
/// gösterilmez.
class PokesSeen extends Notifier<DateTime> {
  String get _key => 'pokesSeenAt.${ref.read(currentUidProvider) ?? '-'}';

  @override
  DateTime build() {
    ref.watch(currentUidProvider);
    // Mikrosaniye: Firestore zamanları mikrosaniyeli; milisaniyeye yuvarlanınca
    // aynı tepki "görülmemiş" sayılıp yeniden gösteriliyordu.
    final us = ref.read(sharedPrefsProvider).getInt(_key);
    return DateTime.fromMicrosecondsSinceEpoch(us ?? 0);
  }

  void markSeen(DateTime at) {
    if (!at.isAfter(state)) return;
    ref.read(sharedPrefsProvider).setInt(_key, at.microsecondsSinceEpoch);
    state = at;
  }
}

final pokesSeenProvider = NotifierProvider<PokesSeen, DateTime>(PokesSeen.new);

/// Henüz gösterilmemiş tepkiler, yalnız bugünkü arkadaşlardan (eski arkadaşın
/// ya da engellenenin tepkisi gösterilmez).
final unseenPokesProvider = Provider<List<({String name, String emoji, DateTime at})>>((ref) {
  final pokes = ref.watch(pokesToMeProvider).value ?? const [];
  if (pokes.isEmpty) return const [];
  final seen = ref.watch(pokesSeenProvider);
  final names = {for (final f in ref.watch(friendViewsProvider)) f.uid: f.user?.displayName};
  return [
    for (final p in pokes)
      if (p.createdAt.isAfter(seen))
        if (names[p.from] case final name? when name.isNotEmpty)
          (name: name, emoji: p.emoji, at: p.createdAt),
  ];
});

/// Aynı arkadaşa son gönderdiğim tepkinin zamanı (bu oturumda). Kuralların
/// 10 sn sınırına takılmadan önce kibarca "biraz bekle" denir.
class PokesSent extends Notifier<Map<String, DateTime>> {
  @override
  Map<String, DateTime> build() => const {};

  void sent(String to, DateTime at) => state = {...state, to: at};
}

final pokesSentProvider = NotifierProvider<PokesSent, Map<String, DateTime>>(PokesSent.new);

/// Sunucuya bağlı mı (D64)? "Çevrimdışı" ancak 5 sn sürerse bildirilir.
/// Arka planda dinlenmez (D59).
final onlineProvider = StreamProvider<bool>((ref) {
  final uid = ref.watch(currentUidProvider);
  if (uid == null) return Stream.value(true);
  return whileVisible(ref, () => settledOnline(ref.watch(userRepoProvider).watchOnline(uid)));
});

final incomingRequestsProvider = StreamProvider<List<FriendRequest>>((ref) {
  final uid = ref.watch(currentUidProvider);
  if (uid == null) return Stream.value(const []);
  return ref.watch(friendRepoProvider).watchIncoming(uid);
});

final outgoingRequestsProvider = StreamProvider<List<FriendRequest>>((ref) {
  final uid = ref.watch(currentUidProvider);
  if (uid == null) return Stream.value(const []);
  return ref.watch(friendRepoProvider).watchOutgoing(uid);
});

/// Dakikada bir tetiklenir; süresi dolan buluşma pinlerinin kaybolması için.
/// Arka planda durur; ön plana dönünce hemen bir kez tetiklenir (D59).
final minuteTickerProvider = StreamProvider<DateTime>(
  (ref) => whileVisible(
    ref,
    () async* {
      yield DateTime.now();
      yield* Stream.periodic(const Duration(seconds: 30), (_) => DateTime.now());
    },
  ),
);

/// Aktif ve süresi dolmamış buluşmalarım (davetli olduklarım dahil).
final meetupsProvider = StreamProvider<List<Meetup>>((ref) {
  final uid = ref.watch(currentUidProvider);
  if (uid == null) return Stream.value(const []);
  return whileVisible(ref, () => ref.watch(meetupRepoProvider).watchMine(uid));
});

final liveMeetupsProvider = Provider<List<Meetup>>((ref) {
  ref.watch(minuteTickerProvider);
  final now = DateTime.now();
  final list = ref.watch(meetupsProvider).value ?? const [];
  // Engellediğim birinin buluşma davetleri görünmez (D43).
  final blocked = ref.watch(blockedUidsProvider).value ?? const <String>{};
  return list
      .where((m) => m.isLive(now) && !blocked.contains(m.ownerId))
      .toList()
    ..sort((a, b) => a.expiresAt.compareTo(b.expiresAt));
});

/// Buluşma sohbeti (D122), eskiden yeniye; engellediklerimin mesajları yok.
final meetupMessagesProvider =
    StreamProvider.autoDispose.family<List<ChatMessage>, String>((ref, meetupId) {
  final blocked = ref.watch(blockedUidsProvider).value ?? const <String>{};
  return whileVisible(
    ref,
    () => ref.watch(chatRepoProvider).watch(meetupId).map(
        (all) => [for (final m in all) if (!blocked.contains(m.from)) m]),
  );
});

/// Sohbette son görülen mesajın zamanı, buluşma başına (yalnız telefonda).
/// Okunmamış sayısı buna göre (D122).
class ChatSeen extends Notifier<Map<String, int>> {
  static String _prefix(String uid) => 'chatSeen.$uid.';

  @override
  Map<String, int> build() {
    final uid = ref.watch(currentUidProvider);
    if (uid == null) return const {};
    final prefs = ref.read(sharedPrefsProvider);
    final prefix = _prefix(uid);
    return {
      for (final k in prefs.getKeys())
        if (k.startsWith(prefix)) k.substring(prefix.length): prefs.getInt(k) ?? 0,
    };
  }

  /// [meetupId] sohbetinde [at]'e kadar görüldü (geriye gitmez).
  void markSeen(String meetupId, DateTime at) {
    final uid = ref.read(currentUidProvider);
    final ms = at.millisecondsSinceEpoch;
    if (uid == null || (state[meetupId] ?? 0) >= ms) return;
    ref.read(sharedPrefsProvider).setInt('${_prefix(uid)}$meetupId', ms);
    state = {...state, meetupId: ms};
  }

  /// Hesap silinince bu kişinin kayıtları.
  static Future<void> forget(SharedPreferences prefs, String uid) async {
    for (final k in prefs.getKeys().where((k) => k.startsWith(_prefix(uid))).toList()) {
      await prefs.remove(k);
    }
  }
}

final chatSeenProvider = NotifierProvider<ChatSeen, Map<String, int>>(ChatSeen.new);

/// Sohbette başkalarının, son görmemden sonra yazdığı mesaj sayısı.
final chatUnreadProvider = Provider.autoDispose.family<int, String>((ref, meetupId) {
  final me = ref.watch(currentUidProvider);
  final seen = ref.watch(chatSeenProvider.select((s) => s[meetupId] ?? 0));
  final messages = ref.watch(meetupMessagesProvider(meetupId)).value ?? const [];
  return messages
      .where((m) => m.from != me && m.createdAt.millisecondsSinceEpoch > seen)
      .length;
});

/// Birebir sohbet (D130), eskiden yeniye.
final directMessagesProvider =
    StreamProvider.autoDispose.family<List<ChatMessage>, String>((ref, peer) {
  final me = ref.watch(currentUidProvider);
  if (me == null) return Stream.value(const []);
  return whileVisible(ref, () => ref.watch(directChatRepoProvider).watch(me, peer));
});

/// Sohbet dizinim (D130): karşı taraf → son mesajın zamanı ve göndereni.
final chatThreadsProvider = StreamProvider<Map<String, ChatThread>>((ref) {
  final me = ref.watch(currentUidProvider);
  if (me == null) return Stream.value(const {});
  return whileVisible(ref, () => ref.watch(directChatRepoProvider).watchThreads(me));
});

/// Okundu bilgisi buluşma sohbetiyle aynı yerde ([ChatSeen]), bu anahtarla.
String directSeenKey(String peer) => 'dm~$peer';

/// [peer]'in benim son bakışımdan sonra yazdığı mesaj var mı (D130).
final directUnreadProvider = Provider.family<bool, String>((ref, peer) {
  final t = ref.watch(chatThreadsProvider.select((s) => s.value?[peer]));
  if (t == null || t.from != peer) return false;
  final seen = ref.watch(chatSeenProvider.select((s) => s[directSeenKey(peer)] ?? 0));
  return t.at.millisecondsSinceEpoch > seen;
});

/// Okunmamış mesajı olan arkadaş sayısı (ana ekranda Arkadaşlar rozeti).
final directUnreadCountProvider = Provider<int>((ref) {
  final friends = ref.watch(friendsProvider).value ?? const [];
  return friends.where((f) => ref.watch(directUnreadProvider(f.friendUid))).length;
});

/// Haritada pini görünecek buluşmalar: kabul ettiklerim (ve sahibi olduklarım).
final acceptedMeetupsProvider = Provider<List<Meetup>>((ref) {
  final uid = ref.watch(currentUidProvider);
  if (uid == null) return const [];
  return ref
      .watch(liveMeetupsProvider)
      .where((m) => m.statusOf(uid) == ParticipantStatus.accepted)
      .toList();
});

final pendingInvitesCountProvider = Provider<int>((ref) {
  final uid = ref.watch(currentUidProvider);
  if (uid == null) return 0;
  return ref
      .watch(liveMeetupsProvider)
      .where((m) => m.statusOf(uid) == ParticipantStatus.invited)
      .length;
});

/// Bir arkadaşın profil + konum + arkadaşlık bilgisi.
class FriendView {
  const FriendView({required this.link, this.user, this.location, this.status});

  final Friendship link;
  final AppUser? user;

  /// null: konum yok (hayalet mod / benimle paylaşmıyor / henüz yok).
  final UserLocation? location;

  /// Süresi dolmamış durumu (D53).
  final UserStatus? status;

  String get uid => link.friendUid;

  /// 15 dakikadan eski konum soluk gösterilir.
  bool isStale(DateTime now) =>
      location != null && now.difference(location!.updatedAt).inMinutes >= 15;
}

final friendViewsProvider = Provider<List<FriendView>>((ref) {
  final friends = ref.watch(friendsProvider).value ?? const [];
  return [
    for (final f in friends)
      FriendView(
        link: f,
        user: ref.watch(userProfileProvider(f.friendUid)).value,
        location: ref.watch(friendLocationProvider(f.friendUid)).value,
        status: ref.watch(liveStatusProvider(f.friendUid)),
      ),
  ]..sort((a, b) => (a.user?.displayName ?? '').compareTo(b.user?.displayName ?? ''));
});

final friendViewProvider = Provider.family<FriendView?, String>((ref, uid) {
  for (final f in ref.watch(friendViewsProvider)) {
    if (f.uid == uid) return f;
  }
  return null;
});
