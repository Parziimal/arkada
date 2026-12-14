// Uçtan uca testin "hesap silme" bölümünden sonra (D94): silinen hesabın Auth
// kaydı ve Firestore verisi emulator'de gerçekten kalmadı mı? Yönetici
// yetkisiyle (kurallar atlanır) bakar; uygulamanın silmesi gereken her yeri
// (AccountRepository.deleteAllData) tek tek dener.
//
// Kullanım:  node scripts/check_deleted.mjs [uid]   (varsayılan: seed.me)
// Çıkış 0: hepsi silinmiş; 1: kalan var. Kalanlar JSON olarak yazılır.
import { connect, emailLookupKey, phoneLookupKey, seed, userById } from './common.mjs';

const uid = process.argv[2] ?? seed.me;
const { db, auth } = connect();
const left = [];

async function mustBeGone(path) {
  if ((await db.doc(path).get()).exists) left.push(path);
}

async function queryMustBeEmpty(label, query) {
  const snap = await query.get();
  for (const d of snap.docs) left.push(`${label}: ${d.ref.path}`);
}

try {
  await auth.getUser(uid);
  left.push(`auth: ${uid}`);
} catch (e) {
  if (e.code !== 'auth/user-not-found') left.push(`auth hatası: ${e.code}`);
}

for (const p of [
  `users/${uid}`,
  `locations/${uid}`,
  `statuses/${uid}`,
  `users/${uid}/private/consent`,
]) {
  await mustBeGone(p);
}
const me = userById(uid);
if (me?.email) await mustBeGone(`lookup/${emailLookupKey(me.email)}`);
if (me?.phone) await mustBeGone(`lookup/${phoneLookupKey(me.phone)}`);

for (const u of seed.users) {
  if (u.uid === uid) continue;
  await mustBeGone(`users/${u.uid}/friends/${uid}`);
  await mustBeGone(`statuses/${u.uid}/replies/${uid}`);
}
for (const sub of ['friends', 'blocked']) {
  await queryMustBeEmpty(sub, db.collection(`users/${uid}/${sub}`));
}
await queryMustBeEmpty('giden istek', db.collection('friendRequests').where('from', '==', uid));
await queryMustBeEmpty('gelen istek', db.collection('friendRequests').where('to', '==', uid));
await queryMustBeEmpty('sahibi olduğu buluşma', db.collection('meetups').where('ownerId', '==', uid));
await queryMustBeEmpty(
  'davetli olduğu buluşma',
  db.collection('meetups').where('invitees', 'array-contains', uid),
);
await queryMustBeEmpty('davet bağlantısı', db.collection('invites').where('ownerUid', '==', uid));
// Buluşma sohbetinde yazdığı mesajlar (D122). Koleksiyon grubu taranır (dizin gerekmez).
const myMessages = (await db.collectionGroup('messages').get()).docs.filter(
  (d) => d.ref.parent.parent?.parent.id === 'meetups' && d.get('from') === uid,
);
if (myMessages.length > 0) left.push(...myMessages.map((d) => d.ref.path));
// Birebir sohbette yazdığı mesajlar ve sohbet dizinindeki kayıtları (D130).
const myDirect = (await db.collectionGroup('messages').get()).docs.filter(
  (d) => d.ref.parent.parent?.parent.id === 'chats' && d.get('from') === uid,
);
if (myDirect.length > 0) left.push(...myDirect.map((d) => d.ref.path));
const myThreads = (await db.collectionGroup('threads').get()).docs.filter(
  (d) => d.ref.parent.parent?.parent.id === 'users' && (d.id === uid || d.ref.parent.parent.id === uid),
);
if (myThreads.length > 0) left.push(...myThreads.map((d) => d.ref.path));
await queryMustBeEmpty('şikâyet', db.collection('reports').where('from', '==', uid));

console.log(JSON.stringify({ uid, left }));
process.exit(left.length ? 1 : 0);
