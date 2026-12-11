import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../data/models/friendship.dart';
import 'app_lifecycle.dart';
import 'providers.dart';
import 'settings_controller.dart';

/// Israrlı takibe karşı uyarılar (DECISIONS D71).
///
/// Konum paylaşan uygulamaların en büyük riski: biri telefonu bir anlığına
/// alıp kendini arkadaş ekler ya da gizlediğin birine paylaşımı yeniden açar.
/// İki önlem:
/// - **Yeni izleyici:** konumunu görebilen biri eklenince haritada şerit
///   kalır ("Ayşe artık konumunu görebilir"). Kapatılınca 7 gün içinde bir
///   hatırlatma daha gelir; şeridi kapatan sen değilsen bile haberin olur.
/// - **Dönemsel hatırlatma:** 30 günde bir "Konumunu N kişi görüyor".
///
/// Bilinen izleyiciler cihazda, hesaba göre saklanır (sunucuya bir şey
/// yazılmaz). Hayalet modda dönemsel hatırlatma beklemeye alınır; o sırada
/// kimse görmüyor.
sealed class ViewerNotice {
  const ViewerNotice();
}

/// Son onaydan beri konumunu görmeye başlayanlar (en yeni sonda).
class NewViewers extends ViewerNotice {
  const NewViewers(this.uids);
  final List<String> uids;
}

/// Dönemsel hatırlatma: konumunu şu an [count] kişi görebiliyor.
class ViewerReminder extends ViewerNotice {
  const ViewerReminder(this.count);
  final int count;
}

/// Testte saati ileri almak için.
final viewerClockProvider = Provider<DateTime Function()>((ref) => DateTime.now);

class ViewerWatch extends Notifier<ViewerNotice?> {
  static const remindEvery = Duration(days: 30);

  /// Yeni izleyici şeridi kapatıldıktan sonra en geç bu kadar sonra hatırlat.
  static const followUpAfter = Duration(days: 7);

  /// İlk açılıştan bu kadar önce kurulmuş arkadaşlık "eski" sayılır.
  static const oldBefore = Duration(days: 1);

  static String knownKey(String uid) => 'viewers.$uid.known';
  static String sinceKey(String uid) => 'viewers.$uid.since';
  static String nextKey(String uid) => 'viewers.$uid.next';

  /// Hesap silinince cihazdaki kayıtlar da gider.
  static Future<void> forget(SharedPreferences prefs, String uid) async {
    await prefs.remove(knownKey(uid));
    await prefs.remove(sinceKey(uid));
    await prefs.remove(nextKey(uid));
  }

  @override
  ViewerNotice? build() {
    // Ön plana her dönüşte yeniden bakılır: uygulama haftalarca bellekte
    // kalsa da dönemsel hatırlatma gecikmez.
    ref.watch(appForegroundProvider);
    final uid = ref.watch(currentUidProvider);
    final friends = ref.watch(friendsProvider);
    final ghost = ref.watch(settingsProvider.select((s) => s.ghostMode));
    // Yeniden yüklenirken eldeki değer eskidir (giriş anında çıkış
    // yapılmış halin boş listesi): onunla karar verilirse bütün arkadaşlar
    // "yeni" görünür.
    if (uid == null || !friends.hasValue || friends.isLoading) return null;
    final list = friends.value!;
    if (list.any((f) => f.ownerUid != uid)) return null;
    final prefs = ref.read(sharedPrefsProvider);
    final now = ref.read(viewerClockProvider)();
    final viewers = <String, Friendship>{
      for (final f in list)
        if (f.shareLocation) f.friendUid: f,
    };

    final stored = prefs.getStringList(knownKey(uid));
    if (stored == null) {
      // Bu cihazda bu hesapla ilk açılış: mevcut arkadaşlar sessizce
      // bilinir sayılır, ilk hatırlatma bir ay sonra.
      prefs.setStringList(knownKey(uid), viewers.keys.toList());
      prefs.setInt(sinceKey(uid), now.millisecondsSinceEpoch);
      prefs.setInt(nextKey(uid), now.add(remindEvery).millisecondsSinceEpoch);
      return null;
    }

    final since = DateTime.fromMillisecondsSinceEpoch(
      prefs.getInt(sinceKey(uid)) ?? now.millisecondsSinceEpoch,
    );
    final known = stored.toSet();
    // Paylaşımı kapatılan (ya da arkadaşlıktan çıkan) unutulur: biri yeniden
    // açarsa yeni izleyici sayılır.
    known.removeWhere((u) => !viewers.containsKey(u));
    var changed = known.length != stored.length;
    final fresh = <Friendship>[];
    for (final f in viewers.values) {
      if (known.contains(f.friendUid)) continue;
      final added = f.since;
      // İlk açılıştan en az bir gün önce kurulmuş arkadaşlık ilk yüklemede
      // (önbellekten eksik gelmiş olabilir) sonradan görünürse yeni sayılmaz.
      // Bir günlük pay: telefon saati ileri olsa da yeni izleyici kaçmasın.
      if (added != null && added.isBefore(since.subtract(oldBefore))) {
        known.add(f.friendUid);
        changed = true;
      } else {
        fresh.add(f);
      }
    }
    if (changed) prefs.setStringList(knownKey(uid), known.toList());

    if (fresh.isNotEmpty) {
      // Sunucu saati henüz gelmemiş (az önce bu telefonda kabul edilmiş)
      // olan en yeni sayılır.
      fresh.sort((a, b) => switch ((a.since, b.since)) {
            (null, null) => 0,
            (null, _) => 1,
            (_, null) => -1,
            (final x?, final y?) => x.compareTo(y),
          });
      return NewViewers([for (final f in fresh) f.friendUid]);
    }
    final next = prefs.getInt(nextKey(uid));
    if (!ghost &&
        viewers.isNotEmpty &&
        (next == null || now.millisecondsSinceEpoch >= next)) {
      return ViewerReminder(viewers.length);
    }
    return null;
  }

  /// Şeridi kapat ya da "Gözden geçir"e dokun.
  void acknowledge() {
    final uid = ref.read(currentUidProvider);
    final notice = state;
    if (uid == null || notice == null) return;
    final prefs = ref.read(sharedPrefsProvider);
    final now = ref.read(viewerClockProvider)();
    switch (notice) {
      case NewViewers(:final uids):
        final known = {...?prefs.getStringList(knownKey(uid)), ...uids};
        prefs.setStringList(knownKey(uid), known.toList());
        final followUp = now.add(followUpAfter).millisecondsSinceEpoch;
        final next = prefs.getInt(nextKey(uid));
        if (next == null || followUp < next) prefs.setInt(nextKey(uid), followUp);
      case ViewerReminder():
        prefs.setInt(nextKey(uid), now.add(remindEvery).millisecondsSinceEpoch);
    }
    ref.invalidateSelf();
  }
}

final viewerWatchProvider =
    NotifierProvider<ViewerWatch, ViewerNotice?>(ViewerWatch.new);
