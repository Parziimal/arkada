import 'dart:async';

import 'package:flutter/widgets.dart' show Locale;
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../core/device/local_alerts.dart';
import '../data/models/meetup.dart';
import '../data/models/status_reply.dart';
import '../l10n/gen/app_localizations.dart';
import '../widgets/time_format.dart';
import 'app_lifecycle.dart';
import 'providers.dart';
import 'settings_controller.dart';

final localAlertsProvider = Provider<LocalAlerts>((ref) => const ChannelLocalAlerts());

/// Testte saati sabitlemek için.
final alertClockProvider = Provider<DateTime Function()>((ref) => DateTime.now);

/// Uygulama arka plandayken telefon bildirimi (D149).
///
/// Anlık bildirim (FCM) için sunucu kodu gerekir; Spark planında yok. Onun
/// yerine uygulama arka plana geçer geçmez ([AppVisibleNow]; D59'daki 30 sn
/// tolerans beklenmez) yalnız seyrek değişen şeyleri dinler ve yenisi gelince
/// yerel bildirim gösterir: arkadaşlık isteği, isteğimin kabulü, buluşma
/// daveti, buluşmada varış, birebir mesaj, dürt, durumuma "Geliyorum"/"Ben de".
/// Arkadaş konumları gibi sık değişenler arka planda yine dinlenmez (D59).
///
/// - Uygulama ancak çalıştığı sürece bildirir: arka planda konum paylaşırken
///   (ön plan servisi) süreç ayakta kalır. Görev listesinden kaydırılınca
///   bildirim gelmez (BLOCKERS).
/// - Yalnız arka plana geçtikten sonra gelenler bildirilir; uygulamaya
///   dönünce perdedeki bildirimler kalkar (rozetler zaten görünüyor).
/// - Mesajın metni bildirimde yazmaz (kilit ekranında görünmesin): "Ayşe
///   sana mesaj yazdı".
///
/// Durum: bu arka plan oturumunda gösterilen bildirim sayısı (testler için).
class EventAlerts extends Notifier<int> {
  @override
  int build() {
    final uid = ref.watch(currentUidProvider);
    final visible = ref.watch(appVisibleNowProvider);
    final enabled = ref.watch(settingsProvider.select((s) => s.eventAlerts));
    final alerts = ref.read(localAlertsProvider);
    if (visible) {
      // Arayüz kurulurken değil, hemen sonra (yerel kanal çağrısı).
      Future.microtask(alerts.cancelAll);
      return 0;
    }
    if (uid == null || !enabled) return 0;

    final since = ref.read(alertClockProvider)();
    final shown = <String>{};
    final subs = <StreamSubscription<Object?>>[];
    ref.onDispose(() {
      for (final s in subs) {
        s.cancel();
      }
    });

    void listen<T>(Stream<T> stream, void Function(T value) onData) {
      subs.add(stream.listen(onData, onError: (_) {}));
    }

    bool fresh(DateTime? at) => at != null && at.isAfter(since);

    listen(ref.read(friendRepoProvider).watchIncoming(uid), (requests) {
      for (final r in requests) {
        if (!fresh(r.createdAt) || _blocked(r.from)) continue;
        final name = r.fromName.isNotEmpty ? r.fromName : _name(r.from);
        if (name == null) continue;
        _show('req:${r.from}', (l) => (l.alertRequestTitle, l.alertRequestBody(name)),
            route: 'friends', shown: shown);
      }
    });

    final reminders = <String, Timer>{};
    ref.onDispose(() {
      for (final t in reminders.values) {
        t.cancel();
      }
    });

    listen(ref.read(meetupRepoProvider).watchMine(uid), (meetups) {
      // Silinen, bitirilen ya da reddedilen buluşmanın hatırlatması kalkar.
      final keep = {
        for (final m in meetups)
          if (m.active && m.statusOf(uid) == ParticipantStatus.accepted) m.id,
      };
      reminders.removeWhere((id, t) {
        if (keep.contains(id)) return false;
        t.cancel();
        return true;
      });
      for (final m in meetups) {
        final mine = m.statusOf(uid);
        // İleri saatli buluşma yaklaşıyor (D153): başlamadan 15 dk önce.
        final start = m.startsAt;
        if (keep.contains(m.id) &&
            start != null &&
            start.isAfter(DateTime.now()) &&
            !_reminded.contains(m.id) &&
            !reminders.containsKey(m.id)) {
          final wait = start.subtract(startReminderLead).difference(DateTime.now());
          reminders[m.id] = Timer(wait.isNegative ? Duration.zero : wait, () {
            if (!_reminded.add(m.id)) return;
            final time = _clock(start);
            _show('soon:${m.id}', (l) => (m.title, l.alertStartsSoonBody(time)),
                route: 'meetups', shown: shown);
          });
        }
        // Katıldığım buluşmada biri noktaya vardı.
        if (mine == ParticipantStatus.accepted) {
          m.arrivals.forEach((who, at) {
            if (who == uid || !fresh(at) || _blocked(who)) return;
            final name = _name(who);
            if (name == null) return;
            _show('arr:${m.id}:$who', (l) => (name, l.alertArrivedBody(m.title)),
                route: 'meetups', shown: shown);
          });
        }
        if (m.ownerId == uid || !fresh(m.createdAt) || _blocked(m.ownerId)) continue;
        if (mine != ParticipantStatus.invited) continue;
        final owner = m.ownerName.isNotEmpty ? m.ownerName : (_name(m.ownerId) ?? '');
        _show(
            'meet:${m.id}',
            (l) => (
                  l.alertInviteTitle,
                  [
                    l.alertInviteBody(owner, m.title),
                    // İleri saatli davet (D153): ne zaman olduğu da yazar.
                    if (m.upcoming(DateTime.now()))
                      l.meetupStartsLabel(_when(l, m.startsAt!)),
                  ].join(' · '),
                ),
            route: 'meetups',
            shown: shown);
      }
    });

    // Gönderdiğim istek kabul edildi: yeni arkadaş. Profili arka planda
    // dinlenmediği için adı bir kez okunur.
    listen(ref.read(friendRepoProvider).watchFriends(uid), (friends) {
      for (final f in friends) {
        if (!fresh(f.since) || _blocked(f.friendUid)) continue;
        final key = 'friend:${f.friendUid}';
        if (shown.contains(key)) continue;
        ref.read(userRepoProvider).getUser(f.friendUid).then((u) {
          final name = u?.displayName ?? '';
          if (name.isEmpty) return;
          _show(key, (l) => (l.alertFriendTitle, l.alertFriendBody(name)),
              route: 'friends', shown: shown);
        }, onError: (_) {});
      }
    });

    listen(ref.read(directChatRepoProvider).watchThreads(uid), (threads) {
      final seen = ref.read(chatSeenProvider);
      threads.forEach((peer, t) {
        if (t.from != peer || !fresh(t.at) || _blocked(peer)) return;
        if (t.at.millisecondsSinceEpoch <= (seen[directSeenKey(peer)] ?? 0)) return;
        final name = _name(peer);
        if (name == null) return;
        _show('dm:$peer:${t.at.millisecondsSinceEpoch}', (l) => (name, l.alertMessageBody),
            id: 'dm:$peer', route: 'chat:$peer', shown: shown);
      });
    });

    listen(ref.read(pokeRepoProvider).watchInbox(uid), (pokes) {
      for (final p in pokes) {
        if (!fresh(p.createdAt) || _blocked(p.from)) continue;
        final name = _name(p.from);
        if (name == null) continue;
        _show('poke:${p.from}:${p.createdAt.millisecondsSinceEpoch}',
            (l) => (name, l.alertPokeBody(p.emoji)),
            id: 'poke:${p.from}', shown: shown);
      }
    });

    listen(ref.read(statusRepoProvider).watchReplies(uid), (replies) {
      final mine = ref.read(myStatusProvider);
      for (final r in replies) {
        if (!fresh(r.createdAt) || _blocked(r.from)) continue;
        // Yalnız şu anki durumuma verilen yanıtlar (eski duruma gelen sayılmaz).
        if (mine == null || r.statusAt != mine.updatedAt) continue;
        final name = _name(r.from);
        if (name == null) continue;
        _show(
            'reply:${r.from}:${r.statusAt.millisecondsSinceEpoch}',
            (l) => (
                  name,
                  r.kind == StatusReply.coming ? l.alertComingBody : l.alertMeTooBody,
                ),
            shown: shown);
      }
    });
    return 0;
  }

  /// Hatırlatması gösterilmiş buluşmalar: arka plana her geçişte yinelenmez.
  final _reminded = <String>{};

  /// Yerel ayar verisi gerektirmeyen 24 saat biçimi (arka planda).
  static String _clock(DateTime t) =>
      '${t.hour.toString().padLeft(2, '0')}:${t.minute.toString().padLeft(2, '0')}';

  String _when(AppLocalizations l, DateTime at) {
    try {
      return dayAndTime(l, l.localeName, at, DateTime.now(), _clock(at));
    } catch (_) {
      return _clock(at);
    }
  }

  bool _blocked(String uid) =>
      (ref.read(blockedUidsProvider).value ?? const <String>{}).contains(uid);

  /// Bugünkü arkadaşın adı; arkadaş değilse (eski arkadaş) `null`.
  String? _name(String uid) {
    final name = ref.read(friendViewProvider(uid))?.user?.displayName;
    return name == null || name.isEmpty ? null : name;
  }

  void _show(
    String key,
    (String, String) Function(AppLocalizations l) text, {
    String? id,
    String? route,
    required Set<String> shown,
  }) {
    if (!ref.mounted || !shown.add(key)) return;
    final l = lookupAppLocalizations(Locale(ref.read(settingsProvider).localeCode));
    final (title, body) = text(l);
    ref.read(localAlertsProvider).show(
          id: (id ?? key).hashCode & 0x7fffffff,
          title: title,
          body: body,
          route: route,
        );
    state = state + 1;
  }
}

/// İleri saatli buluşma hatırlatması başlangıçtan bu kadar önce (D153).
const startReminderLead = Duration(minutes: 15);

final eventAlertsProvider = NotifierProvider<EventAlerts, int>(EventAlerts.new);
