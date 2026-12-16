import 'dart:async';

import 'package:cloud_firestore/cloud_firestore.dart' hide GeoPoint;

import '../core/auth/mock_auth_service.dart';
import '../core/backend/backend.dart' show DemoSimulation;
import '../core/geo/geo.dart';
import '../data/models/app_user.dart';
import '../data/models/chat_message.dart';
import '../data/models/contact_lookup.dart';
import '../data/models/friendship.dart';
import '../data/models/meetup.dart';
import '../data/models/user_location.dart';
import '../data/models/user_status.dart';
import '../data/repositories/direct_chat_repository.dart';
import '../data/repositories/friend_repository.dart';
import '../data/repositories/meetup_repository.dart';
import '../data/repositories/poke_repository.dart';
import '../data/repositories/status_repository.dart';
import 'seed_data.dart';

/// Uygulama içi demo dünyası: seed verisini yazar ve sahte arkadaşları hareket ettirir.
///
/// Botlar (demo kullanıcısı hariç herkes):
/// - kendi konumlarını periyodik olarak yayınlar (hayalet olanlar hariç),
/// - kendilerine gelen arkadaşlık isteklerini birkaç saniye sonra kabul eder,
/// - buluşma davetlerini kabul eder ve buluşmaya olan mesafe/ETA'larını yayınlar,
/// - demo kullanıcısı "🙋 Müsaitim" derse bir arkadaşı "Geliyorum 👋" der (D65),
/// - birebir mesaja kısa bir yanıt yazar, dürtene aynı tepkiyle karşılık verir
///   (D150): bildirimler (D149) demoda da denenebilsin.
class DemoWorld implements DemoSimulation {
  DemoWorld(
    this.db,
    this.seed, {
    this.tick = const Duration(seconds: 3),
    this.replyDelay = const Duration(seconds: 20),
    this.chatReplyDelay = const Duration(seconds: 12),
    this.chatty = true,
    this.acceptDelay = const Duration(seconds: 5),
    this.raceTime = const Duration(seconds: 60),
  });

  final FirebaseFirestore db;
  final SeedData seed;
  final Duration tick;

  /// "Müsaitim"den sonra botun yanıtına kadar geçen süre. Uçtan uca test durumu
  /// birkaç saniyede kaldırır; yanıt o teste karışmasın diye uzun.
  final Duration replyDelay;
  final _answeredStatuses = <DateTime>{};

  /// Bot birebir mesaja ve dürte bu kadar sonra karşılık verir (D150).
  /// Uygulamayı arka plana alıp bildirimi görmeye yetecek kadar uzun.
  final Duration chatReplyDelay;

  /// Mesaja yanıt ve geri dürt açık mı. Uçtan uca testler kapatır
  /// (`DEMO_BOT_CHAT=false`): kendiliğinden gelen kısa notlar akışa karışmasın.
  final bool chatty;
  final _pending = <Timer>[];
  final _answeredChats = <String>{};
  final _answeredPokes = <String>{};
  int _replyIndex = 0;

  /// Botların kısa yanıtları, sırayla.
  static const chatReplies = [
    'Tamam 👍',
    'Haritada görüyorum seni 😊',
    'Birazdan oradayım!',
    'Olur, haber ver ☕',
    '😂👌',
  ];

  /// Bot buluşma davetini bu kadar "düşünüp" kabul eder.
  final Duration acceptDelay;

  /// Yarış modunda (D67) botun noktaya varma süresinin tabanı; her bot
  /// bunun 1–3 katında varır (sıralama her seferinde aynı).
  final Duration raceTime;
  final _races = <String, _BotRace>{};

  late GeoPoint center = seed.center;
  final _start = DateTime.now();
  Timer? _timer;
  final _subs = <StreamSubscription<dynamic>>[];
  final _handledRequests = <String>{};
  bool _recentered = false;

  Iterable<SeedUser> get bots => seed.users.where((u) => u.uid != seed.meUid);

  bool isBot(String uid) => bots.any((b) => b.uid == uid);

  /// Seed hesaplarını mock auth'a ekler.
  void registerAccounts(MockAuthService auth) {
    for (final u in seed.users) {
      auth.addAccount(
        uid: u.uid,
        email: u.email,
        phone: u.phone,
        password: seed.password,
      );
    }
  }

  Future<void> writeSeed() async {
    final batch = db.batch();
    for (final u in seed.users) {
      batch.set(
        db.collection('users').doc(u.uid),
        AppUser(
          uid: u.uid,
          displayName: u.name,
          emoji: u.emoji,
          colorValue: u.color,
        ).toMap()
          ..['ghost'] = u.ghost,
      );
      // Arkadaş bulma: e-posta/telefon profilde değil, özet anahtarlarda (D37).
      for (final key in [emailLookupKey(u.email), phoneLookupKey(u.phone)]) {
        batch.set(db.collection('lookup').doc(key), {'uid': u.uid});
      }
    }
    for (final (a, b) in seed.friendships) {
      final now = Timestamp.now();
      batch.set(db.doc('users/$a/friends/$b'), {
        'since': now,
        'shareLocation': !seed.hidden.contains((a, b)),
      });
      batch.set(db.doc('users/$b/friends/$a'), {
        'since': now,
        'shareLocation': !seed.hidden.contains((b, a)),
      });
    }
    for (final (from, to) in seed.requests) {
      batch.set(
        db.collection('friendRequests').doc(FriendRequest.idFor(from, to)),
        {
          'from': from,
          'to': to,
          'fromName': seed.user(from).name,
          'toName': seed.user(to).name,
          'createdAt': Timestamp.now(),
        },
      );
    }
    for (final m in seed.meetups) {
      final p = offsetMeters(center, m.offset.$1, m.offset.$2);
      final invitees = {m.owner, ...m.invitees}.toList();
      batch.set(db.collection('meetups').doc(m.id), {
        'ownerId': m.owner,
        'ownerName': seed.user(m.owner).name,
        'title': m.title,
        'lat': p.lat,
        'lng': p.lng,
        'createdAt': Timestamp.now(),
        'expiresAt': Timestamp.fromDate(
          DateTime.now().add(Duration(minutes: (m.hours * 60).round())),
        ),
        'active': true,
        'invitees': invitees,
        'participants': {
          for (final u in invitees)
            u: u == m.owner || m.accepted.contains(u) ? 'accepted' : 'invited',
        },
        'progress': <String, dynamic>{},
      });
      final until = DateTime.now().add(Duration(minutes: (m.hours * 60).round()));
      for (final (i, (from, text, ago)) in m.messages.indexed) {
        batch.set(db.collection('meetups').doc(m.id).collection('messages').doc('seed$i'), {
          ...ChatMessage.draft(
            from: from,
            name: seed.user(from).name,
            text: text,
            meetupExpiresAt: until,
          ),
          'createdAt': Timestamp.fromDate(DateTime.now().subtract(Duration(minutes: ago))),
        });
      }
    }
    // Birebir sohbet örnekleri ve iki tarafın sohbet dizini (D130).
    for (final c in seed.chats) {
      final chat = db.collection('chats').doc(DirectChatRepository.chatId(c.a, c.b));
      for (final (i, (from, text, ago)) in c.messages.indexed) {
        batch.set(chat.collection('messages').doc('seed$i'), {
          ...ChatMessage.directDraft(
            from: from,
            to: from == c.a ? c.b : c.a,
            name: seed.user(from).name,
            text: text,
          ),
          'createdAt': Timestamp.fromDate(DateTime.now().subtract(Duration(minutes: ago))),
        });
      }
      if (c.messages.isEmpty) continue;
      final (lastFrom, _, lastAgo) = c.messages.last;
      final thread = {
        'at': Timestamp.fromDate(DateTime.now().subtract(Duration(minutes: lastAgo))),
        'from': lastFrom,
        'expireAt': Timestamp.fromDate(DateTime.now().add(ChatMessage.keepDirect)),
      };
      batch.set(db.doc('users/${c.a}/threads/${c.b}'), thread);
      batch.set(db.doc('users/${c.b}/threads/${c.a}'), thread);
    }
    for (final st in seed.statuses) {
      final preset = StatusPreset.byName(st.preset);
      final now = DateTime.now();
      batch.set(db.collection('statuses').doc(st.uid), {
        'emoji': preset?.emoji ?? '💬',
        'preset': ?preset?.name,
        if (st.text.isNotEmpty) 'text': st.text,
        'hours': st.hours,
        'updatedAt': Timestamp.fromDate(now),
        'expireAt': Timestamp.fromDate(now.add(Duration(hours: st.hours + 1))),
      });
    }
    await batch.commit();
    await _publishBotLocations();
  }

  /// Gerçek konum seed merkezinden çok uzaksa sahte arkadaşları kullanıcının
  /// yanına taşır (demo her şehirde denenebilsin diye). Sadece bir kez.
  @override
  Future<void> recenterIfFar(GeoPoint me) async {
    if (_recentered) return;
    _recentered = true;
    if (haversineMeters(me, center) < 20000) return;
    final old = center;
    center = me;
    // Buluşma noktalarını da taşı.
    for (final m in seed.meetups) {
      final p = offsetMeters(center, m.offset.$1, m.offset.$2);
      await db.collection('meetups').doc(m.id).update({'lat': p.lat, 'lng': p.lng});
    }
    if (old != center) await _publishBotLocations();
  }

  void start() {
    _timer?.cancel();
    _timer = Timer.periodic(tick, (_) => _onTick());
    _subs.add(
      db.collection('friendRequests').snapshots().listen(_onRequests),
    );
    _subs.add(
      db.collection('statuses').doc(seed.meUid).snapshots().listen(_onMyStatus),
    );
    if (!chatty) return;
    _subs.add(
      db.collection('users').doc(seed.meUid).collection('threads').snapshots().listen(_onThreads),
    );
    for (final b in bots) {
      _subs.add(db
          .collection('users')
          .doc(b.uid)
          .collection('pokes')
          .doc(seed.meUid)
          .snapshots()
          .listen((s) => _onPoked(b, s)));
    }
  }

  bool _isFriend(String uid) => seed.friendships
      .any((f) => (f.$1 == seed.meUid && f.$2 == uid) || (f.$2 == seed.meUid && f.$1 == uid));

  void _later(void Function() run) {
    late final Timer t;
    t = Timer(chatReplyDelay, () {
      _pending.remove(t);
      run();
    });
    _pending.add(t);
  }

  /// Demo kullanıcısı bir bota yazdı: bot kısa bir yanıt verir (D150).
  void _onThreads(QuerySnapshot<Map<String, dynamic>> q) {
    for (final d in q.docs) {
      final peer = d.id;
      final data = d.data();
      final at = data['at'];
      if (data['from'] != seed.meUid || at == null || !isBot(peer) || !_isFriend(peer)) continue;
      final key = '$peer:${at is Timestamp ? at.millisecondsSinceEpoch : at}';
      // Tohum sohbeti yanıtlanmaz: yalnız bu oturumda yazılanlar.
      if (at is Timestamp && at.toDate().isBefore(_start)) continue;
      if (!_answeredChats.add(key)) continue;
      final bot = seed.user(peer);
      final text = chatReplies[_replyIndex++ % chatReplies.length];
      _later(() => DirectChatRepository(db)
          .send(me: bot.uid, peer: seed.meUid, name: bot.name, text: text)
          .catchError((_) {}));
    }
  }

  /// Demo kullanıcısı bir botu dürttü: bot aynı tepkiyle karşılık verir.
  void _onPoked(SeedUser bot, DocumentSnapshot<Map<String, dynamic>> s) {
    final d = s.data();
    if (d == null || !_isFriend(bot.uid)) return;
    final at = d['createdAt'];
    if (at is! Timestamp || at.toDate().isBefore(_start)) return;
    if (!_answeredPokes.add('${bot.uid}:${at.millisecondsSinceEpoch}')) return;
    final emoji = d['emoji'] as String? ?? '👋';
    _later(() => PokeRepository(db)
        .send(from: bot.uid, to: seed.meUid, emoji: emoji)
        .catchError((_) {}));
  }

  /// Konumu görünen ilk bot arkadaş, demo kullanıcısının "Müsaitim" durumuna
  /// [replyDelay] sonra "Geliyorum" der (durum o arada değişmediyse).
  void _onMyStatus(DocumentSnapshot<Map<String, dynamic>> snap) {
    final d = snap.data();
    if (!snap.exists || d == null) return;
    final status = UserStatus.fromMap(seed.meUid, d);
    if (status.preset != StatusPreset.available || !_answeredStatuses.add(status.updatedAt)) {
      return;
    }
    final friend = [
      for (final (a, b) in seed.friendships)
        if (a == seed.meUid) b else if (b == seed.meUid) a,
    ].where((uid) => isBot(uid) && !seed.user(uid).ghost).firstOrNull;
    if (friend == null) return;
    Future<void>.delayed(replyDelay, () async {
      final now = await db.collection('statuses').doc(seed.meUid).get();
      final still = now.data();
      if (still == null || UserStatus.fromMap(seed.meUid, still).updatedAt != status.updatedAt) {
        return;
      }
      // Durumumu ondan gizlediysem (D136) göremez, yanıtlayamaz (kurallar gibi).
      final link = await db.collection('users').doc(seed.meUid).collection('friends').doc(friend).get();
      final l = link.data();
      if (l == null || l['shareLocation'] == false || l['noStatus'] == true) return;
      await StatusRepository(db).reply(seed.meUid, friend, status);
    });
  }

  Future<void> _onTick() async {
    await _publishBotLocations();
    await _botsRespondToMeetups();
  }

  double get _t => DateTime.now().difference(_start).inMilliseconds / 1000;

  GeoPoint botPosition(SeedUser u) =>
      _raceOf(u.uid)?.position(DateTime.now()) ?? u.movement.positionAt(center, _t);

  _BotRace? _raceOf(String uid) {
    for (final r in _races.values) {
      if (r.uid == uid) return r;
    }
    return null;
  }

  Duration _raceDuration(String uid) {
    final spread = uid.codeUnits.fold(0, (a, b) => a + b) % 21;
    return raceTime * (1 + spread / 10);
  }

  Future<void> _publishBotLocations() async {
    final t = _t;
    final batch = db.batch();
    for (final u in bots) {
      if (u.ghost) continue;
      final race = _raceOf(u.uid);
      final now = DateTime.now();
      final m = u.movement.at(t);
      final loc = race != null
          ? UserLocation(
              uid: u.uid,
              point: race.position(now),
              updatedAt: now,
              accuracyM: 8,
              heading: bearingDegrees(race.start, race.target),
              speedMps: race.done(now) ? 0 : race.speedMps,
              battery: u.battery,
            )
          : UserLocation(
              uid: u.uid,
              point: offsetMeters(center, m.east, m.north),
              updatedAt: now,
              accuracyM: 8,
              heading: m.heading,
              speedMps: m.speed,
              battery: u.battery,
            );
      batch.set(db.collection('locations').doc(u.uid), loc.toMap());
    }
    await batch.commit();
  }

  Future<void> _onRequests(QuerySnapshot<Map<String, dynamic>> snap) async {
    final repo = FriendRepository(db);
    for (final doc in snap.docs) {
      final r = FriendRequest.fromDoc(doc);
      if (!isBot(r.to) || _handledRequests.contains(r.id)) continue;
      _handledRequests.add(r.id);
      // Bot birkaç saniye "düşünüp" kabul eder.
      Future<void>.delayed(const Duration(seconds: 4), () async {
        final still = await db.collection('friendRequests').doc(r.id).get();
        if (still.exists) await repo.accept(r);
      });
    }
  }

  Future<void> _botsRespondToMeetups() async {
    final repo = MeetupRepository(db);
    final snap =
        await db.collection('meetups').where('active', isEqualTo: true).get();
    // Biten buluşmanın yarışçıları her zamanki hareketlerine döner.
    final active = {for (final d in snap.docs) d.id};
    _races.removeWhere((key, _) => !active.contains(key.split('/').first));
    for (final doc in snap.docs) {
      final m = Meetup.fromDoc(doc);
      for (final uid in m.invitees.where(isBot)) {
        final status = m.statusOf(uid);
        if (status == ParticipantStatus.invited &&
            DateTime.now().difference(m.createdAt ?? DateTime.now()) >=
                acceptDelay) {
          await repo.respond(m.id, uid, true);
        }
        if (status == ParticipantStatus.accepted) {
          final u = seed.user(uid);
          if (u.ghost) continue;
          if (m.race) {
            await _race(repo, m, uid, u);
            continue;
          }
          final d = haversineMeters(botPosition(u), m.point) * 1.3;
          await repo.publishProgress(
            m.id,
            uid,
            MeetupProgress(
              distanceM: d,
              etaS: d / 1.4,
              updatedAt: DateTime.now(),
              arrived: d < 40,
            ),
          );
        }
      }
    }
  }

  /// Yarış modu: bot bulunduğu yerden noktaya düz bir çizgide "sürer",
  /// yolda mesafe/ETA yayınlar, varınca varışını kaydeder.
  Future<void> _race(MeetupRepository repo, Meetup m, String uid, SeedUser u) async {
    final now = DateTime.now();
    final race = _races['${m.id}/$uid'] ??= _BotRace(
      uid: uid,
      start: botPosition(u),
      target: m.point,
      startedAt: now,
      duration: _raceDuration(uid),
    );
    if (race.done(now)) {
      if (m.arrivedAt(uid) == null) await repo.markArrived(m.id, uid);
      return;
    }
    final left = haversineMeters(race.position(now), m.point) * 1.3;
    await repo.publishProgress(
      m.id,
      uid,
      MeetupProgress(
        distanceM: left,
        etaS: race.remaining(now).inMilliseconds / 1000,
        updatedAt: now,
      ),
    );
  }

  void dispose() {
    _timer?.cancel();
    for (final t in _pending) {
      t.cancel();
    }
    _pending.clear();
    for (final s in _subs) {
      s.cancel();
    }
  }
}

/// Yarış modunda bir botun noktaya gidişi (D67).
class _BotRace {
  _BotRace({
    required this.uid,
    required this.start,
    required this.target,
    required this.startedAt,
    required this.duration,
  });

  final String uid;
  final GeoPoint start;
  final GeoPoint target;
  final DateTime startedAt;
  final Duration duration;

  double _fraction(DateTime now) =>
      (now.difference(startedAt).inMilliseconds / duration.inMilliseconds).clamp(0.0, 1.0);

  bool done(DateTime now) => _fraction(now) >= 1;

  Duration remaining(DateTime now) => duration * (1 - _fraction(now));

  double get speedMps =>
      haversineMeters(start, target) / (duration.inMilliseconds / 1000);

  GeoPoint position(DateTime now) {
    final f = _fraction(now);
    return GeoPoint(
      start.lat + (target.lat - start.lat) * f,
      start.lng + (target.lng - start.lng) * f,
    );
  }
}
