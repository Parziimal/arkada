import 'dart:async';

import 'package:cloud_firestore/cloud_firestore.dart' hide GeoPoint;

import '../core/auth/mock_auth_service.dart';
import '../core/backend/backend.dart' show DemoSimulation;
import '../core/geo/geo.dart';
import '../data/models/app_user.dart';
import '../data/models/contact_lookup.dart';
import '../data/models/friendship.dart';
import '../data/models/meetup.dart';
import '../data/models/user_location.dart';
import '../data/models/user_status.dart';
import '../data/repositories/friend_repository.dart';
import '../data/repositories/meetup_repository.dart';
import '../data/repositories/status_repository.dart';
import 'seed_data.dart';

/// Uygulama içi demo dünyası: seed verisini yazar ve sahte arkadaşları hareket ettirir.
///
/// Botlar (demo kullanıcısı hariç herkes):
/// - kendi konumlarını periyodik olarak yayınlar (hayalet olanlar hariç),
/// - kendilerine gelen arkadaşlık isteklerini birkaç saniye sonra kabul eder,
/// - buluşma davetlerini kabul eder ve buluşmaya olan mesafe/ETA'larını yayınlar,
/// - demo kullanıcısı "🙋 Müsaitim" derse bir arkadaşı "Geliyorum 👋" der (D65).
class DemoWorld implements DemoSimulation {
  DemoWorld(
    this.db,
    this.seed, {
    this.tick = const Duration(seconds: 3),
    this.replyDelay = const Duration(seconds: 20),
  });

  final FirebaseFirestore db;
  final SeedData seed;
  final Duration tick;

  /// "Müsaitim"den sonra botun yanıtına kadar geçen süre. Uçtan uca test durumu
  /// birkaç saniyede kaldırır; yanıt o teste karışmasın diye uzun.
  final Duration replyDelay;
  final _answeredStatuses = <DateTime>{};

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
      await StatusRepository(db).reply(seed.meUid, friend, status);
    });
  }

  Future<void> _onTick() async {
    await _publishBotLocations();
    await _botsRespondToMeetups();
  }

  double get _t => DateTime.now().difference(_start).inMilliseconds / 1000;

  GeoPoint botPosition(SeedUser u) => u.movement.positionAt(center, _t);

  Future<void> _publishBotLocations() async {
    final t = _t;
    final batch = db.batch();
    for (final u in bots) {
      if (u.ghost) continue;
      final m = u.movement.at(t);
      final loc = UserLocation(
        uid: u.uid,
        point: offsetMeters(center, m.east, m.north),
        updatedAt: DateTime.now(),
        accuracyM: 8,
        heading: m.heading,
        speedMps: m.speed,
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
    for (final doc in snap.docs) {
      final m = Meetup.fromDoc(doc);
      for (final uid in m.invitees.where(isBot)) {
        final status = m.statusOf(uid);
        if (status == ParticipantStatus.invited &&
            DateTime.now().difference(m.createdAt ?? DateTime.now()) >
                const Duration(seconds: 5)) {
          await repo.respond(m.id, uid, true);
        }
        if (status == ParticipantStatus.accepted) {
          final u = seed.user(uid);
          if (u.ghost) continue;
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

  void dispose() {
    _timer?.cancel();
    for (final s in _subs) {
      s.cancel();
    }
  }
}
