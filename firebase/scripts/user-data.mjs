// Bir kullanıcının Firestore'daki bütün izini bulur ve siler (yönetici tarafı).
//
// Uygulamadaki "Hesabımı sil"in (lib/data/repositories/account_repository.dart,
// D38) yönetici karşılığı. Olay müdahalesinde (kötüye kullanan hesabı kapatma)
// ve uygulamaya erişemeyen birinin KVKK silme talebinde kullanılır
// (docs/OLAY_MUDAHALE.md, DECISIONS D76).
//
// Yönetici SDK'sı kuralları aşar; bu yüzden uygulamanın silemediği tek yönlü
// arkadaşlık kalıntılarını da (users/*/friends/{uid}) temizler.
//
// Bilerek SAKLANANLAR:
// - Başkalarının bu kişi hakkında yaptığı şikâyetler (reports, target = uid):
//   kötüye kullanım kaydı ve olası hukuki talepler için. Gizlilik politikası
//   bunu "güvenlik ve kötüye kullanımı önleme" amacıyla yazıyor.
// - Başkalarının engel listelerindeki kaydı (users/*/blocked/{uid}): onların
//   verisi; kişi geri dönerse engel sürsün.

import { FieldValue } from 'firebase-admin/firestore';

/** Silinecek ya da güncellenecek her şeyi bulur; hiçbir şeyi değiştirmez. */
export async function planUserDeletion(db, uid) {
  if (typeof uid !== 'string' || !/^[A-Za-z0-9_-]{1,128}$/.test(uid)) {
    throw new Error(`Geçersiz uid: ${uid}`);
  }
  const userRef = db.collection('users').doc(uid);
  const statusRef = db.collection('statuses').doc(uid);
  const locationRef = db.collection('locations').doc(uid);

  const [profile, friends, location, status, privateDocs, blocked, ownThreads] = await Promise.all([
    userRef.get(),
    userRef.collection('friends').get(),
    locationRef.get(),
    statusRef.get(),
    userRef.collection('private').get(),
    userRef.collection('blocked').get(),
    userRef.collection('threads').get(),
  ]);
  const statusReplies = await statusRef.collection('replies').get();

  const q = (col, field, op, value) => db.collection(col).where(field, op, value).get();
  const [sent, received, owned, invited, invites, lookups, reportsFrom] = await Promise.all([
    q('friendRequests', 'from', '==', uid),
    q('friendRequests', 'to', '==', uid),
    q('meetups', 'ownerId', '==', uid),
    q('meetups', 'invitees', 'array-contains', uid),
    q('invites', 'ownerUid', '==', uid),
    q('lookup', 'uid', '==', uid),
    q('reports', 'from', '==', uid),
  ]);

  // Başkalarının arkadaş listelerinde ben (iki yönlü olanlar ve tek yönlü
  // kalıntılar). Küçük ölçekte (Spark, ≈30 etkin kullanıcı) bütün profilleri
  // gezmek sorun değil; listDocuments profili silinmiş ama alt belgesi kalmış
  // kullanıcıları da verir.
  const allUsers = await db.collection('users').listDocuments();
  const reverseRefs = allUsers.filter((u) => u.id !== uid).map((u) => u.collection('friends').doc(uid));
  const reverse = [];
  for (let i = 0; i < reverseRefs.length; i += 300) {
    reverse.push(...(await db.getAll(...reverseRefs.slice(i, i + 300))));
  }
  const reverseFriends = reverse.filter((s) => s.exists).map((s) => s.ref);

  // Arkadaşların durumlarına verdiğim "Geliyorum" yanıtları. Belge kimliği
  // yanıtlayanın uid'si; koleksiyon grubunda kimliğe göre süzülür.
  const replies = await db.collectionGroup('replies').get();
  const myReplies = replies.docs
    .filter((d) => d.id === uid && d.ref.parent.parent?.parent.id === 'statuses')
    .map((d) => d.ref);

  const ownedIds = new Set(owned.docs.map((d) => d.id));
  const meetupsToLeave = invited.docs.filter((d) => !ownedIds.has(d.id)).map((d) => d.ref);

  // Buluşma sohbeti (D122): yazdığım mesajlar ve sahibi olduğum buluşmaların
  // bütün mesajları. Koleksiyon grubu taranır (dizin gerekmez).
  const messages = await db.collectionGroup('messages').get();
  const chatRefs = messages.docs
    .filter((d) => d.ref.parent.parent?.parent.id === 'meetups')
    .filter((d) => d.get('from') === uid || ownedIds.has(d.ref.parent.parent.id))
    .map((d) => d.ref);

  // Birebir sohbet (D130): yazdığım mesajlar (karşı tarafınki onun verisi;
  // arkadaşlık bitince okunamaz, 7 günde TTL ile gider) ve sohbet dizinleri:
  // benimki ve başkalarının dizinindeki kaydım (users/*/threads/{uid}).
  const directRefs = messages.docs
    .filter((d) => d.ref.parent.parent?.parent.id === 'chats' && d.get('from') === uid)
    .map((d) => d.ref);
  const threads = await db.collectionGroup('threads').get();
  const threadRefs = [
    ...ownThreads.docs.map((d) => d.ref),
    ...threads.docs
      .filter((d) => d.id === uid && d.ref.parent.parent?.parent.id === 'users')
      .map((d) => d.ref),
  ];

  const deletes = [
    locationRef,
    ...statusReplies.docs.map((d) => d.ref),
    statusRef,
    ...myReplies,
    ...friends.docs.map((d) => d.ref),
    ...reverseFriends,
    ...sent.docs.map((d) => d.ref),
    ...received.docs.map((d) => d.ref),
    ...chatRefs,
    ...directRefs,
    ...threadRefs,
    ...owned.docs.map((d) => d.ref),
    ...invites.docs.map((d) => d.ref),
    ...lookups.docs.map((d) => d.ref),
    ...privateDocs.docs.map((d) => d.ref),
    ...blocked.docs.map((d) => d.ref),
    ...reportsFrom.docs.map((d) => d.ref),
    userRef,
  ];
  return {
    uid,
    hasProfile: profile.exists,
    hasLocation: location.exists,
    hasStatus: status.exists,
    counts: {
      friends: friends.size,
      oneWayLeftovers: reverseFriends.filter((r) => !friends.docs.some((f) => f.id === r.parent.parent.id)).length,
      requests: sent.size + received.size,
      meetupsOwned: owned.size,
      meetupsToLeave: meetupsToLeave.length,
      invites: invites.size,
      lookups: lookups.size,
      replies: myReplies.length + statusReplies.size,
      messages: chatRefs.length,
      directMessages: directRefs.length,
      threads: threadRefs.length,
      privateDocs: privateDocs.size,
      blocked: blocked.size,
      reportsFrom: reportsFrom.size,
    },
    deletes,
    meetupsToLeave,
  };
}

/** Planı uygular. Sıra: önce konum (arkadaşlar hemen görmez), profil en sonda. */
export async function deleteUserData(db, uid) {
  const plan = await planUserDeletion(db, uid);
  const writer = db.bulkWriter();
  writer.onWriteError((err) => err.failedAttempts < 5);
  // Konum önce ve ayrı: silme yarıda kalsa bile kimse konumu görmesin.
  await plan.deletes[0].delete();
  for (const ref of plan.meetupsToLeave) {
    // Firebase uid'leri harf/rakamdan oluşur; noktalı alan yolu güvenli.
    writer.update(ref, {
      invitees: FieldValue.arrayRemove(uid),
      [`participants.${uid}`]: FieldValue.delete(),
      [`progress.${uid}`]: FieldValue.delete(),
      [`arrivals.${uid}`]: FieldValue.delete(),
    });
  }
  for (const ref of plan.deletes.slice(1, -1)) writer.delete(ref);
  await writer.close();
  // Profil en sonda, bilinmeyen alt koleksiyonlarıyla birlikte; arada yeniden
  // yazılmış olabilecek konum ve durum bir kez daha.
  await db.recursiveDelete(db.collection('statuses').doc(uid));
  await db.recursiveDelete(plan.deletes.at(-1));
  await plan.deletes[0].delete();
  return plan;
}

/** Plan özetini insan okunur yazar. */
export function describePlan(plan) {
  const c = plan.counts;
  return [
    `uid: ${plan.uid}`,
    `  profil: ${plan.hasProfile ? 'var' : 'yok'}, konum: ${plan.hasLocation ? 'var' : 'yok'}, durum: ${plan.hasStatus ? 'var' : 'yok'}`,
    `  arkadaşlık: ${c.friends} (tek yönlü kalıntı: ${c.oneWayLeftovers}), istek: ${c.requests}`,
    `  buluşma: ${c.meetupsOwned} silinecek, ${c.meetupsToLeave} buluşmadan ayrılacak`,
    `  davet: ${c.invites}, arama kaydı: ${c.lookups}, yanıt: ${c.replies}`,
    `  rıza/özel: ${c.privateDocs}, engel listesi: ${c.blocked}, gönderdiği şikâyet: ${c.reportsFrom}`,
    `  toplam silinecek belge: ${plan.deletes.length}`,
  ].join('\n');
}
