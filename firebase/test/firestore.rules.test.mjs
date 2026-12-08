// Firestore güvenlik kuralları testleri.
// Çalıştır:  npm run test:rules   (Firestore emulator'ü otomatik başlatır)
import { readFileSync } from 'node:fs';
import { after, before, beforeEach, describe, test } from 'node:test';

import {
  assertFails,
  assertSucceeds,
  initializeTestEnvironment,
} from '@firebase/rules-unit-testing';
import {
  Timestamp,
  deleteDoc,
  doc,
  getDoc,
  getDocs,
  collection,
  query,
  serverTimestamp,
  setDoc,
  updateDoc,
  where,
  writeBatch,
} from 'firebase/firestore';

let env;

const loc = () => ({
  lat: 40.99,
  lng: 29.03,
  accuracy: 5,
  heading: 0,
  speed: 0,
  updatedAt: Timestamp.now(),
});

const db = (uid) => env.authenticatedContext(uid).firestore();
const anon = () => env.unauthenticatedContext().firestore();

// Yönetici olarak veri hazırla (kurallar atlanır)
async function seed(fn) {
  await env.withSecurityRulesDisabled(async (ctx) => fn(ctx.firestore()));
}

async function makeFriends(a, b, { aShares = true, bShares = true } = {}) {
  await seed(async (f) => {
    await setDoc(doc(f, `users/${a}/friends/${b}`), { since: Timestamp.now(), shareLocation: aShares });
    await setDoc(doc(f, `users/${b}/friends/${a}`), { since: Timestamp.now(), shareLocation: bShares });
  });
}

before(async () => {
  env = await initializeTestEnvironment({
    projectId: 'demo-arkada-rules',
    firestore: {
      rules: readFileSync(new URL('../firestore.rules', import.meta.url), 'utf8'),
      host: '127.0.0.1',
      port: 8080,
    },
  });
});

after(async () => {
  await env?.cleanup();
});

beforeEach(async () => {
  await env.clearFirestore();
  await seed(async (f) => {
    for (const [uid, name] of [['ali', 'Ali'], ['banu', 'Banu'], ['cem', 'Cem']]) {
      await setDoc(doc(f, `users/${uid}`), { displayName: name, email: `${uid}@x.com` });
    }
    await setDoc(doc(f, 'locations/ali'), loc());
  });
});

describe('konumlar', () => {
  test('giriş yapmamış kimse konum okuyamaz', async () => {
    await assertFails(getDoc(doc(anon(), 'locations/ali')));
  });

  test('arkadaş olmayan konum okuyamaz', async () => {
    await assertFails(getDoc(doc(db('banu'), 'locations/ali')));
  });

  test('sadece istek gönderilmişken (kabul edilmeden) konum okunamaz', async () => {
    await assertSucceeds(setDoc(doc(db('ali'), 'friendRequests/ali_banu'), {
      from: 'ali', to: 'banu', fromName: 'Ali', createdAt: serverTimestamp(),
    }));
    await assertFails(getDoc(doc(db('banu'), 'locations/ali')));
  });

  test('onaylı arkadaş konum okuyabilir', async () => {
    await makeFriends('ali', 'banu');
    await assertSucceeds(getDoc(doc(db('banu'), 'locations/ali')));
  });

  test('sahibi paylaşımı o kişiye kapatınca okunamaz (tek tek kapatma)', async () => {
    await makeFriends('ali', 'banu', { aShares: false });
    await makeFriends('ali', 'cem');
    await assertFails(getDoc(doc(db('banu'), 'locations/ali')));
    await assertSucceeds(getDoc(doc(db('cem'), 'locations/ali')));
  });

  test('kendi konumunu yazabilir/silebilir, başkasınınkini yazamaz', async () => {
    await assertSucceeds(setDoc(doc(db('banu'), 'locations/banu'), loc()));
    await assertSucceeds(deleteDoc(doc(db('banu'), 'locations/banu')));
    await makeFriends('ali', 'banu');
    await assertFails(setDoc(doc(db('banu'), 'locations/ali'), loc()));
    await assertFails(deleteDoc(doc(db('banu'), 'locations/ali')));
  });

  test('geçersiz konum verisi reddedilir', async () => {
    await assertFails(setDoc(doc(db('banu'), 'locations/banu'), { ...loc(), lat: 123 }));
    await assertFails(setDoc(doc(db('banu'), 'locations/banu'), { ...loc(), extra: 1 }));
  });
});

describe('arkadaşlık', () => {
  test('istek sadece kendi adına ve doğru kimlikle gönderilir', async () => {
    await assertFails(setDoc(doc(db('cem'), 'friendRequests/ali_banu'), {
      from: 'ali', to: 'banu', fromName: 'Ali', createdAt: serverTimestamp(),
    }));
    await assertFails(setDoc(doc(db('ali'), 'friendRequests/ali_ali'), {
      from: 'ali', to: 'ali', fromName: 'Ali', createdAt: serverTimestamp(),
    }));
    await assertFails(setDoc(doc(db('ali'), 'friendRequests/xyz'), {
      from: 'ali', to: 'banu', fromName: 'Ali', createdAt: serverTimestamp(),
    }));
  });

  test('istekte bulunan kişi kendini karşı tarafın arkadaşı yapamaz', async () => {
    await setDoc(doc(db('ali'), 'friendRequests/ali_banu'), {
      from: 'ali', to: 'banu', fromName: 'Ali', createdAt: serverTimestamp(),
    });
    // Ali, Banu'nun listesine kendini ekleyemez (Banu kabul etmedi).
    await assertFails(setDoc(doc(db('ali'), 'users/banu/friends/ali'), {
      since: serverTimestamp(), shareLocation: true,
    }));
    await assertFails(setDoc(doc(db('ali'), 'users/ali/friends/banu'), {
      since: serverTimestamp(), shareLocation: true,
    }));
  });

  test('istek olmadan arkadaşlık oluşturulamaz', async () => {
    await assertFails(setDoc(doc(db('banu'), 'users/banu/friends/ali'), {
      since: serverTimestamp(), shareLocation: true,
    }));
  });

  test('alıcı kabul eder: iki taraf + istek silme tek batch', async () => {
    await setDoc(doc(db('ali'), 'friendRequests/ali_banu'), {
      from: 'ali', to: 'banu', fromName: 'Ali', createdAt: serverTimestamp(),
    });
    const f = db('banu');
    const batch = writeBatch(f);
    batch.set(doc(f, 'users/banu/friends/ali'), { since: serverTimestamp(), shareLocation: true });
    batch.set(doc(f, 'users/ali/friends/banu'), { since: serverTimestamp(), shareLocation: true });
    batch.delete(doc(f, 'friendRequests/ali_banu'));
    await assertSucceeds(batch.commit());
    await assertSucceeds(getDoc(doc(db('banu'), 'locations/ali')));
  });

  test('istekleri sadece taraflar görür; alıcı sorgusu çalışır', async () => {
    await setDoc(doc(db('ali'), 'friendRequests/ali_banu'), {
      from: 'ali', to: 'banu', fromName: 'Ali', createdAt: serverTimestamp(),
    });
    await assertSucceeds(getDocs(query(collection(db('banu'), 'friendRequests'), where('to', '==', 'banu'))));
    await assertFails(getDoc(doc(db('cem'), 'friendRequests/ali_banu')));
    await assertFails(getDocs(collection(db('cem'), 'friendRequests')));
  });

  test('paylaşım ayarını sadece sahibi değiştirir', async () => {
    await makeFriends('ali', 'banu');
    await assertSucceeds(updateDoc(doc(db('ali'), 'users/ali/friends/banu'), { shareLocation: false }));
    await assertFails(updateDoc(doc(db('banu'), 'users/ali/friends/banu'), { shareLocation: true }));
    await assertFails(updateDoc(doc(db('ali'), 'users/ali/friends/banu'), { since: Timestamp.now() }));
  });

  test('iki taraf da arkadaşlığı silebilir; üçüncü kişi silemez', async () => {
    await makeFriends('ali', 'banu');
    await assertFails(deleteDoc(doc(db('cem'), 'users/ali/friends/banu')));
    await assertSucceeds(deleteDoc(doc(db('banu'), 'users/ali/friends/banu')));
    await assertSucceeds(deleteDoc(doc(db('banu'), 'users/banu/friends/ali')));
    await assertFails(getDoc(doc(db('banu'), 'locations/ali')));
  });

  test('arkadaş listesini sadece taraflar okur', async () => {
    await makeFriends('ali', 'banu');
    await assertSucceeds(getDocs(collection(db('ali'), 'users/ali/friends')));
    await assertFails(getDocs(collection(db('cem'), 'users/ali/friends')));
  });
});

describe('profiller', () => {
  test('herkes profil okur, sadece sahibi yazar', async () => {
    await assertSucceeds(getDoc(doc(db('cem'), 'users/ali')));
    await assertFails(getDoc(doc(anon(), 'users/ali')));
    await assertSucceeds(setDoc(doc(db('ali'), 'users/ali'), { displayName: 'Ali 2' }, { merge: true }));
    await assertFails(setDoc(doc(db('cem'), 'users/ali'), { displayName: 'Hack' }, { merge: true }));
    await assertFails(setDoc(doc(db('ali'), 'users/ali'), { displayName: 'Ali', isAdmin: true }));
  });
});

describe('buluşmalar', () => {
  const meetup = (owner, invitees) => ({
    ownerId: owner,
    ownerName: owner,
    title: 'Kahve',
    lat: 40.99,
    lng: 29.03,
    createdAt: serverTimestamp(),
    expiresAt: Timestamp.fromMillis(Date.now() + 3600e3),
    active: true,
    invitees,
    participants: Object.fromEntries(invitees.map((u) => [u, u === owner ? 'accepted' : 'invited'])),
    progress: {},
  });

  beforeEach(async () => {
    await seed((f) => setDoc(doc(f, 'meetups/m1'), meetup('ali', ['ali', 'banu'])));
  });

  test('başkası adına buluşma oluşturulamaz', async () => {
    await assertSucceeds(setDoc(doc(db('ali'), 'meetups/m2'), meetup('ali', ['ali', 'cem'])));
    await assertFails(setDoc(doc(db('cem'), 'meetups/m3'), meetup('ali', ['ali', 'cem'])));
  });

  test('sadece davetliler okur', async () => {
    await assertSucceeds(getDoc(doc(db('banu'), 'meetups/m1')));
    await assertFails(getDoc(doc(db('cem'), 'meetups/m1')));
    await assertSucceeds(getDocs(query(collection(db('banu'), 'meetups'),
      where('invitees', 'array-contains', 'banu'), where('active', '==', true))));
  });

  test('davetli sadece kendi durumunu ve ETA\'sını yazar', async () => {
    await assertSucceeds(updateDoc(doc(db('banu'), 'meetups/m1'), { 'participants.banu': 'accepted' }));
    await assertSucceeds(updateDoc(doc(db('banu'), 'meetups/m1'), {
      'progress.banu': { distanceM: 100, etaS: 60, updatedAt: Timestamp.now(), arrived: false },
    }));
    await assertFails(updateDoc(doc(db('banu'), 'meetups/m1'), { 'participants.ali': 'declined' }));
    await assertFails(updateDoc(doc(db('banu'), 'meetups/m1'), { active: false }));
    await assertFails(updateDoc(doc(db('cem'), 'meetups/m1'), { 'participants.cem': 'accepted' }));
  });

  test('sadece sahibi bitirir', async () => {
    await assertFails(updateDoc(doc(db('banu'), 'meetups/m1'), { active: false }));
    await assertSucceeds(updateDoc(doc(db('ali'), 'meetups/m1'), { active: false }));
  });
});
