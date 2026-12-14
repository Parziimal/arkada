import 'dart:convert';

import 'package:cloud_firestore/cloud_firestore.dart';

import '../../core/auth/auth_service.dart';
import 'direct_chat_repository.dart';
import 'user_repository.dart';

/// "Verilerimi indir" (GELISTIRME_PLANI §3.4, D104): kişinin sunucudaki bütün
/// verisi tek bir JSON belgesinde. KVKK md. 11 (bilgi talep etme) ve GDPR md.
/// 15 (erişim) ile 20 (taşınabilirlik).
///
/// Hesap silmenin (D38, [AccountRepository]) dokunduğu yolların hepsi okunur;
/// yalnız kişinin kendisi hakkındaki veriler. Başkalarından yalnız kişinin
/// uygulamada zaten gördüğü şey var: arkadaşın uid'si ve görünen adı. Arkadaşların
/// konumu ve durumu dışa aktarılmaz.
class DataExportRepository {
  DataExportRepository(this._db);

  final FirebaseFirestore _db;

  /// Biçim sürümü: alanlar değişirse artar. 2: tepkiler (D109), 3: yaklaşık
  /// konum (D110), 4: buluşma sohbeti mesajlarım (D122), 5: birebir sohbette
  /// yazdıklarım ve sohbet dizinim (D130).
  static const format = 'arkada-export-5';

  Future<Map<String, Object?>> collect(AuthUser user, {DateTime? now}) async {
    final uid = user.uid;
    // Sunucudan oku: çevrimdışıysa hata ver, önbellekteki eksik bir kopyayı
    // "bütün verin" diye vermeyelim.
    const server = GetOptions(source: Source.server);
    final users = _db.collection('users');
    final me = users.doc(uid);

    Future<Map<String, Object?>?> one(DocumentReference<Map<String, dynamic>> ref) async {
      final s = await ref.get(server);
      return s.exists ? _plain(s.data()) : null;
    }

    Future<List<Map<String, Object?>>> many(Query<Map<String, dynamic>> q) async {
      final s = await q.get(server);
      return [
        for (final d in s.docs) {'id': d.id, ..._plain(d.data())},
      ];
    }

    final friends = await many(me.collection('friends'));
    for (final f in friends) {
      final u = await users.doc(f['id']! as String).get(server);
      f['displayName'] = u.data()?['displayName'];
    }
    // Arkadaşların durumlarına verdiğim yanıtlar (D65).
    final myReplies = <Map<String, Object?>>[];
    for (final f in friends) {
      final fid = f['id']! as String;
      final r = await one(_db.collection('statuses').doc(fid).collection('replies').doc(uid));
      if (r != null) myReplies.add({'to': fid, ...r});
    }
    // Arkadaşlara gönderdiğim son tepkiler (D109).
    final myPokes = <Map<String, Object?>>[];
    for (final f in friends) {
      final fid = f['id']! as String;
      final p = await one(users.doc(fid).collection('pokes').doc(uid));
      if (p != null) myPokes.add({'to': fid, ...p});
    }
    final lookup = <Map<String, Object?>>[];
    for (final key in UserRepository.lookupKeysFor(user)) {
      final r = await one(_db.collection('lookup').doc(key));
      if (r != null && r['uid'] == uid) lookup.add({'key': key, ...r});
    }
    // Buluşma sohbetlerinde yazdığım mesajlar (D122); başkalarınınki değil.
    final myMessages = <Map<String, Object?>>[];
    final meetups = _db.collection('meetups');
    for (final m in (await meetups.where('invitees', arrayContains: uid).get(server)).docs) {
      final mine = await many(meetups.doc(m.id).collection('messages').where('from', isEqualTo: uid));
      for (final msg in mine) {
        myMessages.add({'meetup': m.id, ...msg});
      }
    }
    // Birebir sohbette yazdığım mesajlar (D130); karşı tarafınki onun verisi.
    final myDirect = <Map<String, Object?>>[];
    final direct = await DirectChatRepository(_db).mine(uid, options: server);
    for (final MapEntry(key: peer, value: docs) in direct.entries) {
      for (final d in docs) {
        myDirect.add({'id': d.id, ..._plain(d.data()), 'to': peer});
      }
    }
    final requests = _db.collection('friendRequests');
    final status = _db.collection('statuses').doc(uid);

    return {
      'format': format,
      'exportedAt': (now ?? DateTime.now()).toUtc().toIso8601String(),
      'account': {
        'uid': uid,
        'email': ?user.email,
        'phone': ?user.phone,
      },
      'profile': await one(me),
      'consent': await one(me.collection('private').doc('consent')),
      'location': await one(_db.collection('locations').doc(uid)),
      'approxLocation': await one(_db.collection('approxLocations').doc(uid)),
      'status': await one(status),
      'repliesToMyStatus': await many(status.collection('replies')),
      'myRepliesToFriends': myReplies,
      'pokesToMe': await many(me.collection('pokes')),
      'myPokesToFriends': myPokes,
      'friends': friends,
      'friendRequests': {
        'sent': await many(requests.where('from', isEqualTo: uid)),
        'received': await many(requests.where('to', isEqualTo: uid)),
      },
      'meetups': await many(
        _db.collection('meetups').where('invitees', arrayContains: uid),
      ),
      'myMeetupMessages': myMessages,
      'myDirectMessages': myDirect,
      'chatThreads': await many(me.collection('threads')),
      'blocked': await many(me.collection('blocked')),
      'reports': await many(_db.collection('reports').where('from', isEqualTo: uid)),
      'invites': await many(_db.collection('invites').where('ownerUid', isEqualTo: uid)),
      'searchKeys': lookup,
    };
  }

  /// Okunabilir, girintili JSON.
  static String encode(Map<String, Object?> data) =>
      const JsonEncoder.withIndent('  ').convert(data);

  /// Firestore türlerini JSON'a çevirir: zaman ISO 8601 (UTC), konum
  /// enlem/boylam, belge yolu metin.
  static Map<String, Object?> _plain(Map<String, dynamic>? m) =>
      {for (final e in (m ?? const {}).entries) e.key: _value(e.value)};

  static Object? _value(Object? v) => switch (v) {
        Timestamp t => t.toDate().toUtc().toIso8601String(),
        DateTime d => d.toUtc().toIso8601String(),
        GeoPoint g => {'lat': g.latitude, 'lng': g.longitude},
        DocumentReference r => r.path,
        Blob b => base64Encode(b.bytes),
        Map m => {for (final e in m.entries) '${e.key}': _value(e.value)},
        List l => [for (final x in l) _value(x)],
        _ => v,
      };
}
