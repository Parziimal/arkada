import 'package:cloud_firestore/cloud_firestore.dart';

import '../../core/auth/auth_service.dart';
import 'chat_repository.dart';
import 'consent_repository.dart';
import 'direct_chat_repository.dart';
import 'invite_repository.dart';
import 'poke_repository.dart';
import 'safety_repository.dart';
import 'status_repository.dart';
import 'user_repository.dart';

/// "Hesabımı sil": kişinin Firestore'daki bütün izini siler (DECISIONS D38).
///
/// Sıra önemli: güvenlik kuralları bazı adımlarda hâlâ profilin/arkadaşlığın
/// var olmasını bekliyor; profil en sona kalır. Firebase Auth hesabı bu
/// sınıfın İŞİ DEĞİL: çağıran, veriler silindikten sonra siler.
///
/// Silinenler:
/// 1. `locations/{uid}`, `statuses/{uid}` ve ona gelen yanıtlar
/// 2. arkadaşlıklar, iki taraf da (`users/{uid}/friends/*` ve `users/*/friends/{uid}`);
///    arkadaşların durumuna verdiğim yanıtlar (`statuses/*/replies/{uid}`) ve
///    gönderdiğim son tepkiler (`users/*/pokes/{uid}`, D109)
/// 3. gelen ve giden arkadaşlık istekleri
/// 4. sahibi olduğum buluşmalar sohbetiyle silinir; davetli olduklarımdaki
///    sohbet mesajlarım silinir ve ayrılırım (D122); birebir sohbetlerde
///    yazdığım mesajlar ve sohbet dizini kayıtları, iki taraftaki (D130)
/// 5. `lookup/` arama kayıtlarım, `users/{uid}/private/consent` rıza kaydım,
///    engel listem, bana gelen tepkiler ve gönderdiğim şikâyetler
/// 6. `users/{uid}` profilim
class AccountRepository {
  AccountRepository(this._db);

  final FirebaseFirestore _db;

  /// Firestore toplu yazım sınırı 500; güvenli pay bırak.
  static const _batchLimit = 400;

  Future<void> deleteAllData(AuthUser user) async {
    final uid = user.uid;
    // Önce sunucudan oku: çevrimdışıysa hemen hata verir, yarım silme olmaz
    // (önbellekten okunan eksik bir listeyle silmeye başlamayalım).
    const server = GetOptions(source: Source.server);
    final friends = await _db
        .collection('users')
        .doc(uid)
        .collection('friends')
        .get(server);
    final requests = _db.collection('friendRequests');
    final sent = await requests.where('from', isEqualTo: uid).get(server);
    final received = await requests.where('to', isEqualTo: uid).get(server);
    final meetups = await _db
        .collection('meetups')
        .where('invitees', arrayContains: uid)
        .get(server);

    // 1) Konum: arkadaşlar beni hemen görmez olur.
    final location = _db.collection('locations').doc(uid);
    await location.delete();
    // Yalnız semt gören arkadaşlar için yuvarlanmış konum (D110).
    await _db.collection('approxLocations').doc(uid).delete();
    // Durumum ve ona gelen yanıtlar (D65).
    await StatusRepository(_db).clear(uid);

    // 2) Arkadaşlıklar (iki taraf), arkadaşların durumuna verdiğim yanıtlar ve
    // onlara gönderdiğim son tepkiler.
    final pokes = PokeRepository(_db);
    await _deleteAll([
      for (final f in friends.docs) ...[
        _db.collection('statuses').doc(f.id).collection('replies').doc(uid),
        pokes.sentTo(f.id, uid),
        f.reference,
        _db.collection('users').doc(f.id).collection('friends').doc(uid),
      ],
    ]);

    // 3) Arkadaşlık istekleri (gelen + giden).
    await _deleteAll([
      for (final d in [...sent.docs, ...received.docs]) d.reference,
    ]);

    // 4) Buluşmalar: sahibiysem sohbetiyle sil, davetliysem sohbetteki
    // mesajlarımı silip ayrıl (D122).
    final chat = ChatRepository(_db);
    for (final m in meetups.docs) {
      if (m.data()['ownerId'] == uid) {
        await chat.clear(m.id);
        await m.reference.delete();
      } else {
        await chat.deleteMine(m.id, uid);
        await m.reference.update({
          'invitees': FieldValue.arrayRemove([uid]),
          'participants.$uid': FieldValue.delete(),
          'progress.$uid': FieldValue.delete(),
          'arrivals.$uid': FieldValue.delete(),
        });
      }
    }

    // Birebir sohbet (D130): yazdığım mesajlar ve iki taraftaki dizin kayıtları.
    // Kendi mesajlarımı arkadaşlık silindikten sonra da okuyup silebilirim.
    await DirectChatRepository(_db).deleteAll(uid);

    // Takip durdurulmadan hemen önce yola çıkmış bir konum yazımı belgeyi
    // yeniden oluşturmuş olabilir: bir kez daha sil.
    await location.delete();

    // Davet bağlantılarım (D63): açan kişi artık olmayan birine istek göndermesin.
    await InviteRepository(_db).deleteAllOf(uid);

    // 5) Arama kayıtları ve rıza kaydı, 6) profil.
    final users = UserRepository(_db);
    await users.removeLookups(user);
    await ConsentRepository(_db).delete(uid);
    await pokes.clearInbox(uid);
    await SafetyRepository(_db).deleteMine(uid);
    await users.deleteProfile(uid);
  }

  Future<void> _deleteAll(
    List<DocumentReference<Map<String, dynamic>>> refs,
  ) async {
    for (var i = 0; i < refs.length; i += _batchLimit) {
      final batch = _db.batch();
      for (final r in refs.skip(i).take(_batchLimit)) {
        batch.delete(r);
      }
      await batch.commit();
    }
  }
}
