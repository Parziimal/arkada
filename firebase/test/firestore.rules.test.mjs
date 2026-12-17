// Firestore güvenlik kuralları testleri.
// Çalıştır:  npm run test:rules   (Firestore emulator'ü otomatik başlatır)
import assert from 'node:assert/strict';
import { createHash } from 'node:crypto';
import { readFileSync } from 'node:fs';
import { after, before, beforeEach, describe, test } from 'node:test';

import {
  assertFails,
  assertSucceeds,
  initializeTestEnvironment,
} from '@firebase/rules-unit-testing';
import {
  Timestamp,
  arrayRemove,
  deleteDoc,
  deleteField,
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

const db = (uid, token) => env.authenticatedContext(uid, token).firestore();
const anon = () => env.unauthenticatedContext().firestore();

// Uygulamadaki lib/data/models/contact_lookup.dart ile aynı anahtarlar
const sha = (s) => createHash('sha256').update(s, 'utf8').digest('hex');
const emailKey = (e) => `e_${sha(e.trim().toLowerCase())}`;
const phoneKey = (p) => `p_${sha(p)}`;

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
      await setDoc(doc(f, `users/${uid}`), { displayName: name });
    }
    await setDoc(doc(f, 'locations/ali'), loc());
  });
});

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

  test('yer etiketi yalnız ev / iş / okul; yerin koordinatı yazılamaz (D111)', async () => {
    for (const place of ['home', 'work', 'school']) {
      await assertSucceeds(setDoc(doc(db('banu'), 'locations/banu'), { ...loc(), place }));
    }
    await assertFails(setDoc(doc(db('banu'), 'locations/banu'), { ...loc(), place: 'Moda Cad. 12' }));
    await assertFails(setDoc(doc(db('banu'), 'locations/banu'), { ...loc(), place: 1 }));
    await assertFails(setDoc(doc(db('banu'), 'locations/banu'), { ...loc(), place: 'home', homeLat: 40.99 }));
  });

  test('pil durumu: 0–100 tam sayı ve şarjda mı, ikisi birlikte (D116)', async () => {
    const put = (extra) => setDoc(doc(db('banu'), 'locations/banu'), { ...loc(), ...extra });
    await assertSucceeds(put({ battery: 10, charging: false }));
    await assertSucceeds(put({ battery: 0, charging: true }));
    await assertSucceeds(put({ battery: 100, charging: true }));
    await assertFails(put({ battery: -5, charging: false }));
    await assertFails(put({ battery: 105, charging: false }));
    await assertFails(put({ battery: 12.5, charging: false }));
    await assertFails(put({ battery: '50', charging: false }));
    await assertFails(put({ battery: 50, charging: 'evet' }));
    await assertFails(put({ battery: 50 }));
    await assertFails(put({ charging: true }));
  });

  test('sahte konum işareti yalnız doğruysa yazılır (D133)', async () => {
    const put = (extra) => setDoc(doc(db('banu'), 'locations/banu'), { ...loc(), ...extra });
    await assertSucceeds(put({ mock: true }));
    await assertFails(put({ mock: false }));
    await assertFails(put({ mock: 'evet' }));
  });
});

describe('yaklaşık konum: yalnız semt (D110)', () => {
  const approx = () => ({
    lat: 41.005, lng: 29.006, updatedAt: Timestamp.now(), expireAt: Timestamp.fromMillis(Date.now() + 7 * 86400e3),
  });
  const setApprox = (owner, viewer, on) => seed(async (f) => {
    await updateDoc(doc(f, `users/${owner}/friends/${viewer}`), { approx: on });
  });

  beforeEach(async () => {
    await seed(async (f) => { await setDoc(doc(f, 'approxLocations/ali'), approx()); });
  });

  test('yalnız semt seçilen arkadaş tam konumu okuyamaz, yuvarlanmışı okur', async () => {
    await makeFriends('ali', 'banu');
    await makeFriends('ali', 'cem');
    await setApprox('ali', 'banu', true);
    await assertFails(getDoc(doc(db('banu'), 'locations/ali')));
    await assertSucceeds(getDoc(doc(db('banu'), 'approxLocations/ali')));
    // Tam konumu gören arkadaş ikisini de okur; sahibi de.
    await assertSucceeds(getDoc(doc(db('cem'), 'locations/ali')));
    await assertSucceeds(getDoc(doc(db('cem'), 'approxLocations/ali')));
    await assertSucceeds(getDoc(doc(db('ali'), 'approxLocations/ali')));
    // Seçim geri alınınca tam konum yeniden okunur.
    await setApprox('ali', 'banu', false);
    await assertSucceeds(getDoc(doc(db('banu'), 'locations/ali')));
  });

  test('paylaşım kapalıysa ya da arkadaş değilse yaklaşık konum da okunmaz', async () => {
    await makeFriends('ali', 'banu', { aShares: false });
    await setApprox('ali', 'banu', true);
    await assertFails(getDoc(doc(db('banu'), 'approxLocations/ali')));
    await assertFails(getDoc(doc(db('cem'), 'approxLocations/ali')));
    await assertFails(getDoc(doc(anon(), 'approxLocations/ali')));
  });

  test('seçimi yalnız sahibi yapar, yalnız evet/hayır', async () => {
    await makeFriends('ali', 'banu');
    await assertSucceeds(updateDoc(doc(db('ali'), 'users/ali/friends/banu'), { approx: true }));
    await assertSucceeds(updateDoc(doc(db('ali'), 'users/ali/friends/banu'), { approx: false, shareLocation: true }));
    await assertFails(updateDoc(doc(db('banu'), 'users/ali/friends/banu'), { approx: false }));
    await assertFails(updateDoc(doc(db('ali'), 'users/ali/friends/banu'), { approx: 'evet' }));
    // Yeni arkadaşlık tam konumla başlar: alan oluştururken yazılamaz.
    await assertSucceeds(setDoc(doc(db('ali'), 'friendRequests/ali_cem'), {
      from: 'ali', to: 'cem', fromName: 'Ali', createdAt: serverTimestamp(),
    }));
    await assertFails(setDoc(doc(db('cem'), 'users/cem/friends/ali'), {
      since: serverTimestamp(), shareLocation: true, approx: true,
    }));
  });

  test('yalnız sahibi yazar ve siler; doğruluk, hız, yön tutulmaz', async () => {
    await makeFriends('ali', 'banu');
    await assertSucceeds(setDoc(doc(db('banu'), 'approxLocations/banu'), approx()));
    await assertSucceeds(setDoc(doc(db('banu'), 'approxLocations/banu'), { lat: 41.005, lng: 29.006, updatedAt: Timestamp.now() }));
    await assertFails(setDoc(doc(db('banu'), 'approxLocations/ali'), approx()));
    await assertFails(deleteDoc(doc(db('banu'), 'approxLocations/ali')));
    await assertFails(setDoc(doc(db('banu'), 'approxLocations/banu'), { ...approx(), accuracy: 5 }));
    await assertFails(setDoc(doc(db('banu'), 'approxLocations/banu'), { ...approx(), speed: 3 }));
    await assertFails(setDoc(doc(db('banu'), 'approxLocations/banu'), { ...approx(), lat: 95 }));
    await assertFails(setDoc(doc(db('banu'), 'approxLocations/banu'), { ...approx(), updatedAt: 'dün' }));
    await assertFails(setDoc(doc(db('banu'), 'approxLocations/banu'), { ...approx(), expireAt: 7 }));
    await assertSucceeds(deleteDoc(doc(db('banu'), 'approxLocations/banu')));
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
  test('uid ile okunur, sadece sahibi yazar', async () => {
    await assertSucceeds(getDoc(doc(db('cem'), 'users/ali')));
    await assertFails(getDoc(doc(anon(), 'users/ali')));
    await assertSucceeds(setDoc(doc(db('ali'), 'users/ali'), { displayName: 'Ali 2' }, { merge: true }));
    await assertFails(setDoc(doc(db('cem'), 'users/ali'), { displayName: 'Hack' }, { merge: true }));
    await assertFails(setDoc(doc(db('ali'), 'users/ali'), { displayName: 'Ali', isAdmin: true }));
  });

  test('kullanıcılar listelenemez / sorgulanamaz (toplu çekme yok)', async () => {
    await assertFails(getDocs(collection(db('cem'), 'users')));
    await assertFails(getDocs(query(collection(db('cem'), 'users'), where('displayNameLower', '==', 'ali'))));
  });

  test('profile e-posta/telefon yazılamaz; alan türleri denetlenir', async () => {
    await assertFails(setDoc(doc(db('ali'), 'users/ali'), { displayName: 'Ali', email: 'ali@x.com' }));
    await assertFails(setDoc(doc(db('ali'), 'users/ali'), { displayName: 'Ali', phone: '+905551112233' }));
    await assertFails(setDoc(doc(db('ali'), 'users/ali'), { displayName: 'Ali', ghost: 'evet' }));
    await assertFails(setDoc(doc(db('ali'), 'users/ali'), { displayName: 'Ali', color: 'pembe' }));
    await assertFails(setDoc(doc(db('ali'), 'users/ali'), { displayName: 'x'.repeat(61) }));
    await assertSucceeds(setDoc(doc(db('ali'), 'users/ali'), {
      displayName: 'Ali', displayNameLower: 'ali', emoji: '🧑‍🚀', color: 4294934443, ghost: false,
    }));
  });

  test('eski profildeki e-posta/telefon alanları silinerek güncellenebilir', async () => {
    await seed((f) => setDoc(doc(f, 'users/ali'), { displayName: 'Ali', email: 'ali@x.com', phone: '+90' }));
    await assertFails(setDoc(doc(db('ali'), 'users/ali'), { ghost: true }, { merge: true }));
    await assertSucceeds(setDoc(doc(db('ali'), 'users/ali'),
      { ghost: true, email: deleteField(), phone: deleteField() }, { merge: true }));
  });

  test('kişi kendi profilini silebilir, başkasınınkini silemez', async () => {
    await assertFails(deleteDoc(doc(db('cem'), 'users/ali')));
    await assertSucceeds(deleteDoc(doc(db('ali'), 'users/ali')));
  });
});

describe('açık rıza kaydı', () => {
  const consent = (extra = {}) => ({
    version: 3, acceptedAt: serverTimestamp(), locale: 'tr', ageConfirmed: true, termsAccepted: true, ...extra,
  });

  test('yalnız sahibi yazar ve okur', async () => {
    await assertSucceeds(setDoc(doc(db('ali'), 'users/ali/private/consent'), consent()));
    await assertSucceeds(getDoc(doc(db('ali'), 'users/ali/private/consent')));
    await assertFails(getDoc(doc(db('cem'), 'users/ali/private/consent')));
    await assertFails(setDoc(doc(db('cem'), 'users/ali/private/consent'), consent()));
    await assertFails(getDocs(collection(db('cem'), 'users/ali/private')));
  });

  test('alanlar denetlenir: sunucu zamanı, 13+ onayı, sürüm, başka belge yok', async () => {
    const ref = doc(db('ali'), 'users/ali/private/consent');
    await assertFails(setDoc(ref, consent({ ageConfirmed: false })));
    await assertFails(setDoc(ref, consent({ acceptedAt: Timestamp.fromMillis(0) })));
    await assertFails(setDoc(ref, consent({ version: 0 })));
    await assertFails(setDoc(ref, consent({ version: '1' })));
    await assertFails(setDoc(ref, consent({ locale: 'x'.repeat(9) })));
    await assertFails(setDoc(ref, consent({ extra: 1 })));
    // Kullanım koşulları kabul edilmeden yazılamaz (D68).
    await assertFails(setDoc(ref, consent({ termsAccepted: false })));
    await assertFails(setDoc(ref, { version: 3, acceptedAt: serverTimestamp(), locale: 'tr', ageConfirmed: true }));
    await assertFails(setDoc(doc(db('ali'), 'users/ali/private/other'), consent()));
    await assertSucceeds(setDoc(ref, consent()));
    await assertSucceeds(setDoc(ref, consent({ version: 2, locale: 'en' })));
  });

  test('sahibi silebilir, başkası silemez', async () => {
    await seed((f) => setDoc(doc(f, 'users/ali/private/consent'), { version: 1 }));
    await assertFails(deleteDoc(doc(db('cem'), 'users/ali/private/consent')));
    await assertSucceeds(deleteDoc(doc(db('ali'), 'users/ali/private/consent')));
  });
});

describe('kendiliğinden silme alanı (TTL, D44)', () => {
  const later = () => Timestamp.fromMillis(Date.now() + 7 * 86400e3);
  test('konum, istek ve buluşmada expireAt zaman damgası olabilir; başka tür olamaz', async () => {
    await makeFriends('ali', 'banu');
    await assertSucceeds(setDoc(doc(db('banu'), 'locations/banu'), { ...loc(), expireAt: later() }));
    await assertFails(setDoc(doc(db('banu'), 'locations/banu'), { ...loc(), expireAt: 'yarın' }));
    // Saati geride kalmış telefon: geçmiş tarih de reddedilmez (yalnız tür denetimi).
    await assertSucceeds(setDoc(doc(db('banu'), 'locations/banu'), { ...loc(), expireAt: Timestamp.fromMillis(0) }));
    await assertSucceeds(setDoc(doc(db('ali'), 'friendRequests/ali_cem'), {
      from: 'ali', to: 'cem', fromName: 'Ali', createdAt: serverTimestamp(), expireAt: later(),
    }));
    await assertFails(setDoc(doc(db('cem'), 'friendRequests/cem_banu'), {
      from: 'cem', to: 'banu', fromName: 'Cem', createdAt: serverTimestamp(), expireAt: 5,
    }));
    await assertSucceeds(setDoc(doc(db('ali'), 'meetups/t1'), { ...meetup('ali', ['ali', 'banu']), expireAt: later() }));
    await assertFails(setDoc(doc(db('ali'), 'meetups/t2'), { ...meetup('ali', ['ali', 'banu']), expireAt: true }));
  });
});

describe('engelleme ve şikâyet', () => {
  const req = (from, to) => setDoc(doc(db(from), `friendRequests/${from}_${to}`), {
    from, to, fromName: from, createdAt: serverTimestamp(),
  });

  test('engel listesi yalnız sahibine açık', async () => {
    await assertSucceeds(setDoc(doc(db('ali'), 'users/ali/blocked/cem'), { createdAt: serverTimestamp() }));
    await assertSucceeds(getDocs(collection(db('ali'), 'users/ali/blocked')));
    await assertFails(getDoc(doc(db('cem'), 'users/ali/blocked/cem')));
    await assertFails(setDoc(doc(db('cem'), 'users/ali/blocked/banu'), { createdAt: serverTimestamp() }));
    await assertFails(setDoc(doc(db('ali'), 'users/ali/blocked/ali'), { createdAt: serverTimestamp() }));
    await assertFails(setDoc(doc(db('ali'), 'users/ali/blocked/banu'), { createdAt: serverTimestamp(), not: 'x' }));
    await assertSucceeds(deleteDoc(doc(db('ali'), 'users/ali/blocked/cem')));
  });

  test('engellenen kişi istek gönderemez; engelleyen de gönderemez', async () => {
    await seed((f) => setDoc(doc(f, 'users/ali/blocked/cem'), { createdAt: Timestamp.now() }));
    await assertFails(req('cem', 'ali'));
    await assertFails(req('ali', 'cem'));
    await assertSucceeds(req('banu', 'ali'));
  });

  test('engellerken arkadaşlık ve istekler silinebilir (uygulamadaki sırayla)', async () => {
    await makeFriends('ali', 'cem');
    await seed((f) => setDoc(doc(f, 'friendRequests/cem_ali'), { from: 'cem', to: 'ali', fromName: 'Cem' }));
    const f = db('ali');
    await assertSucceeds(setDoc(doc(f, 'users/ali/blocked/cem'), { createdAt: serverTimestamp() }));
    const b = writeBatch(f);
    b.delete(doc(f, 'users/ali/friends/cem'));
    b.delete(doc(f, 'users/cem/friends/ali'));
    await assertSucceeds(b.commit());
    for (const [from, to] of [['ali', 'cem'], ['cem', 'ali']]) {
      const q = await assertSucceeds(getDocs(query(collection(f, 'friendRequests'),
        where('from', '==', from), where('to', '==', to))));
      for (const d of q.docs) await assertSucceeds(deleteDoc(d.ref));
    }
    // Artık konumumu göremez.
    await seed((x) => setDoc(doc(x, 'locations/ali'), loc()));
    await assertFails(getDoc(doc(db('cem'), 'locations/ali')));
  });

  test('şikâyet: alanlar denetlenir; şikâyet edilen ve başkası okuyamaz', async () => {
    const r = (extra = {}) => ({
      from: 'ali', target: 'cem', reason: 'spam', createdAt: serverTimestamp(), ...extra,
    });
    await assertFails(setDoc(doc(db('ali'), 'reports/r0'), r({ from: 'banu' })));
    await assertFails(setDoc(doc(db('ali'), 'reports/r0'), r({ target: 'ali' })));
    await assertFails(setDoc(doc(db('ali'), 'reports/r0'), r({ reason: 'kötü' })));
    await assertFails(setDoc(doc(db('ali'), 'reports/r0'), r({ note: 'x'.repeat(501) })));
    await assertFails(setDoc(doc(db('ali'), 'reports/r0'), r({ createdAt: Timestamp.fromMillis(0) })));
    await assertSucceeds(setDoc(doc(db('ali'), 'reports/r1'), r({ note: 'sahte hesap' })));
    await assertFails(getDoc(doc(db('cem'), 'reports/r1')));
    await assertFails(getDocs(collection(db('banu'), 'reports')));
    await assertFails(updateDoc(doc(db('ali'), 'reports/r1'), { reason: 'other' }));
    // Gönderen kendi şikâyetlerini bulup silebilir (hesabı silme).
    const mine = await assertSucceeds(getDocs(query(collection(db('ali'), 'reports'), where('from', '==', 'ali'))));
    assert.equal(mine.size, 1);
    await assertSucceeds(deleteDoc(doc(db('ali'), 'reports/r1')));
  });
});

describe('arkadaş bulma (lookup)', () => {
  const aliMail = { email: 'ali@x.com', email_verified: true };

  test('doğrulanmış e-postasının anahtarına kendi uid’ini yazabilir', async () => {
    await assertSucceeds(setDoc(doc(db('ali', aliMail), `lookup/${emailKey('ali@x.com')}`), { uid: 'ali' }));
    // Büyük/küçük harf ve boşluk farkı aynı anahtara gider
    assert.equal(emailKey(' ALI@x.com '), emailKey('ali@x.com'));
  });

  test('doğrulanmamış e-postayla yazamaz (taklit önlemi)', async () => {
    await assertFails(setDoc(doc(db('ali', { email: 'ali@x.com', email_verified: false }),
      `lookup/${emailKey('ali@x.com')}`), { uid: 'ali' }));
  });

  test('başkasının e-postasına / başkası adına yazamaz', async () => {
    await assertFails(setDoc(doc(db('cem', { email: 'cem@x.com', email_verified: true }),
      `lookup/${emailKey('ali@x.com')}`), { uid: 'cem' }));
    await assertFails(setDoc(doc(db('ali', aliMail), `lookup/${emailKey('ali@x.com')}`), { uid: 'cem' }));
    await assertFails(setDoc(doc(db('ali', aliMail), `lookup/${emailKey('ali@x.com')}`),
      { uid: 'ali', email: 'ali@x.com' }));
  });

  test('telefon: sadece kendi doğrulanmış numarası', async () => {
    const tok = { phone_number: '+905551112233' };
    await assertSucceeds(setDoc(doc(db('banu', tok), `lookup/${phoneKey('+905551112233')}`), { uid: 'banu' }));
    await assertFails(setDoc(doc(db('banu', tok), `lookup/${phoneKey('+905559998877')}`), { uid: 'banu' }));
    await assertFails(setDoc(doc(db('cem'), `lookup/${phoneKey('+905551112233')}`), { uid: 'cem' }));
  });

  test('tam anahtarla okunur; listelenemez; sadece sahibi siler', async () => {
    const key = emailKey('ali@x.com');
    await seed((f) => setDoc(doc(f, `lookup/${key}`), { uid: 'ali' }));
    await assertSucceeds(getDoc(doc(db('cem'), `lookup/${key}`)));
    await assertFails(getDoc(doc(anon(), `lookup/${key}`)));
    await assertFails(getDocs(collection(db('cem'), 'lookup')));
    await assertFails(getDocs(query(collection(db('cem'), 'lookup'), where('uid', '==', 'ali'))));
    await assertFails(deleteDoc(doc(db('cem'), `lookup/${key}`)));
    await assertSucceeds(deleteDoc(doc(db('ali'), `lookup/${key}`)));
  });

  test('e-postanın gerçek sahibi eski (sahipsiz) kaydı devralabilir', async () => {
    const key = emailKey('ali@x.com');
    await seed((f) => setDoc(doc(f, `lookup/${key}`), { uid: 'eski' }));
    await assertSucceeds(setDoc(doc(db('ali', aliMail), `lookup/${key}`), { uid: 'ali' }));
  });
});

describe('istek doğrulamaları', () => {
  test('istek: sunucu zamanı, kısa isim, var olan hedef', async () => {
    await assertFails(setDoc(doc(db('ali'), 'friendRequests/ali_banu'), {
      from: 'ali', to: 'banu', fromName: 'Ali', createdAt: Timestamp.fromMillis(0),
    }));
    await assertFails(setDoc(doc(db('ali'), 'friendRequests/ali_banu'), {
      from: 'ali', to: 'banu', fromName: 'A'.repeat(61), createdAt: serverTimestamp(),
    }));
    await assertFails(setDoc(doc(db('ali'), 'friendRequests/ali_yok'), {
      from: 'ali', to: 'yok', fromName: 'Ali', createdAt: serverTimestamp(),
    }));
    await assertSucceeds(setDoc(doc(db('ali'), 'friendRequests/ali_banu'), {
      from: 'ali', to: 'banu', fromName: 'Ali', toName: 'Banu', createdAt: serverTimestamp(),
    }));
  });

  test('uygulamanın istek akışı: ters isteği sorguyla arar, belgeyle değil', async () => {
    // Var olmayan isteği kimliğiyle okumak reddedilir (resource == null)...
    await assertFails(getDoc(doc(db('ali'), 'friendRequests/banu_ali')));
    // ...ama "bana gelen, banu'dan" sorgusu izinli.
    const q = query(collection(db('ali'), 'friendRequests'),
      where('from', '==', 'banu'), where('to', '==', 'ali'));
    assert.equal((await assertSucceeds(getDocs(q))).size, 0);
    await seed((f) => setDoc(doc(f, 'friendRequests/banu_ali'), { from: 'banu', to: 'ali', fromName: 'Banu' }));
    assert.equal((await assertSucceeds(getDocs(q))).size, 1);
  });

  test('konum: ek alanların türü denetlenir', async () => {
    await assertFails(setDoc(doc(db('banu'), 'locations/banu'), { ...loc(), accuracy: 'çok' }));
    await assertFails(setDoc(doc(db('banu'), 'locations/banu'), { ...loc(), updatedAt: 'şimdi' }));
  });
});

describe('buluşmalar', () => {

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
      'progress.banu': { distanceM: 100, etaS: 60, updatedAt: serverTimestamp(), arrived: false },
    }));
    await assertFails(updateDoc(doc(db('banu'), 'meetups/m1'), { 'participants.ali': 'declined' }));
    await assertFails(updateDoc(doc(db('banu'), 'meetups/m1'), { active: false }));
    await assertFails(updateDoc(doc(db('cem'), 'meetups/m1'), { 'participants.cem': 'accepted' }));
  });

  test('ilerleme kaydı: yalnız dört alan, sayılar ve sunucu saati', async () => {
    const write = (who, p) => updateDoc(doc(db(who), 'meetups/m1'), { [`progress.${who}`]: p });
    const ok = { distanceM: 100, etaS: 60, updatedAt: serverTimestamp(), arrived: false };
    // Telefon saati (eski ya da ileri) kabul edilmez.
    await assertFails(write('banu', { ...ok, updatedAt: Timestamp.now() }));
    await assertFails(write('banu', { ...ok, updatedAt: Timestamp.fromMillis(Date.now() + 3600e3) }));
    await assertFails(write('banu', { ...ok, distanceM: -1 }));
    await assertFails(write('banu', { ...ok, etaS: 'yakında' }));
    await assertFails(write('banu', { ...ok, arrived: 'evet' }));
    await assertFails(write('banu', { ...ok, extra: 'x'.repeat(1000) }));
    await assertFails(write('banu', 'yakındayım'));
    await assertSucceeds(write('banu', ok));
    await assertSucceeds(write('ali', ok));
    await assertFails(write('ali', { ...ok, updatedAt: Timestamp.now() }));
    // Başka alana dokunurken kendi değişmeyen kaydı yeniden denetlenmez.
    await assertSucceeds(updateDoc(doc(db('banu'), 'meetups/m1'), { 'participants.banu': 'accepted' }));
  });

  test('sadece sahibi bitirir', async () => {
    await assertFails(updateDoc(doc(db('banu'), 'meetups/m1'), { active: false }));
    await assertSucceeds(updateDoc(doc(db('ali'), 'meetups/m1'), { active: false }));
  });
  test('oluştururken başkası "kabul etti" yazılamaz; alanlar ve süre denetlenir', async () => {
    const ok = meetup('ali', ['ali', 'cem']);
    await assertFails(setDoc(doc(db('ali'), 'meetups/m4'), {
      ...ok, participants: { ali: 'accepted', cem: 'accepted' },
    }));
    await assertFails(setDoc(doc(db('ali'), 'meetups/m4'), { ...ok, participants: { ali: 'accepted' } }));
    await assertFails(setDoc(doc(db('ali'), 'meetups/m4'), { ...ok, spam: true }));
    await assertFails(setDoc(doc(db('ali'), 'meetups/m4'), { ...ok, title: '' }));
    await assertFails(setDoc(doc(db('ali'), 'meetups/m4'), { ...ok, title: 'x'.repeat(81) }));
    await assertFails(setDoc(doc(db('ali'), 'meetups/m4'), {
      ...ok, expiresAt: Timestamp.fromMillis(Date.now() + 8 * 24 * 3600e3),
    }));
    await assertFails(setDoc(doc(db('ali'), 'meetups/m4'), { ...ok, expiresAt: Timestamp.fromMillis(Date.now() - 1000) }));
    await assertFails(setDoc(doc(db('ali'), 'meetups/m4'), { ...ok, createdAt: Timestamp.fromMillis(0) }));
    await assertFails(setDoc(doc(db('ali'), 'meetups/m4'), { ...ok, progress: { cem: { distanceM: 1 } } }));
    await assertSucceeds(setDoc(doc(db('ali'), 'meetups/m4'), ok));
  });

  test('davetli buluşmadan tamamen ayrılabilir, başkasını çıkaramaz', async () => {
    await seed((f) => setDoc(doc(f, 'meetups/m5'), meetup('ali', ['ali', 'banu', 'cem'])));
    await assertFails(updateDoc(doc(db('banu'), 'meetups/m5'), {
      invitees: arrayRemove('cem'), 'participants.cem': deleteField(),
    }));
    await assertFails(updateDoc(doc(db('banu'), 'meetups/m5'), {
      invitees: arrayRemove('banu', 'cem'), 'participants.banu': deleteField(),
    }));
    await assertSucceeds(updateDoc(doc(db('banu'), 'meetups/m5'), {
      invitees: arrayRemove('banu'), 'participants.banu': deleteField(), 'progress.banu': deleteField(),
    }));
    await assertFails(getDoc(doc(db('banu'), 'meetups/m5')));
    // Sahibi bu yolla ayrılamaz (buluşmayı siler)
    await assertFails(updateDoc(doc(db('ali'), 'meetups/m5'), {
      invitees: arrayRemove('ali'), 'participants.ali': deleteField(),
    }));
  });
});

describe('buluşma sohbeti (D122)', () => {
  const msg = (from, extra = {}) => ({
    from, name: from, text: 'Yoldayım 🚶', createdAt: serverTimestamp(),
    expireAt: Timestamp.fromMillis(Date.now() + 8 * 86400e3), ...extra,
  });
  beforeEach(async () => {
    await seed((f) => setDoc(doc(f, 'meetups/m1'), {
      ...meetup('ali', ['ali', 'banu', 'cem']),
      participants: { ali: 'accepted', banu: 'invited', cem: 'declined' },
    }));
  });

  test('davetliler okur ve yazar; geri çeviren yalnız okur; yabancı hiçbiri', async () => {
    const msgs = (u) => collection(db(u), 'meetups/m1/messages');
    await assertSucceeds(setDoc(doc(msgs('ali'), 'a1'), msg('ali')));
    await assertSucceeds(setDoc(doc(msgs('banu'), 'b1'), msg('banu')));
    await assertFails(setDoc(doc(msgs('cem'), 'c1'), msg('cem')));
    await assertFails(setDoc(doc(msgs('dila'), 'd1'), msg('dila')));
    await assertFails(setDoc(doc(anon(), 'meetups/m1/messages/x'), msg('ali')));
    const all = await assertSucceeds(getDocs(msgs('cem')));
    assert.equal(all.size, 2);
    await assertSucceeds(getDocs(msgs('banu')));
    await assertFails(getDocs(msgs('dila')));
    await assertFails(getDoc(doc(msgs('dila'), 'a1')));
    await assertFails(getDocs(collection(anon(), 'meetups/m1/messages')));
    await assertFails(deleteDoc(doc(anon(), 'meetups/m1/messages/a1')));
    // Olmayan buluşmaya yazılmaz.
    await assertFails(setDoc(doc(db('ali'), 'meetups/yok/messages/x'), msg('ali')));
  });

  test('alanlar denetlenir: kendi adına, 1–500 harf, sunucu saati, düzenleme yok', async () => {
    const ref = doc(db('banu'), 'meetups/m1/messages/b1');
    await assertFails(setDoc(ref, msg('ali'))); // başkası adına
    await assertFails(setDoc(ref, msg('banu', { text: '' })));
    await assertFails(setDoc(ref, msg('banu', { text: 'x'.repeat(501) })));
    await assertFails(setDoc(ref, msg('banu', { text: 42 })));
    await assertFails(setDoc(ref, msg('banu', { name: 'x'.repeat(61) })));
    await assertFails(setDoc(ref, msg('banu', { createdAt: Timestamp.now() })));
    await assertFails(setDoc(ref, msg('banu', { expireAt: 'yarın' })));
    await assertFails(setDoc(ref, msg('banu', { lat: 40.99 }))); // boylamsız
    await assertFails(setDoc(ref, msg('banu', { lng: 29.02 }))); // enlemsiz
    await assertFails(setDoc(ref, msg('banu', { lat: 91, lng: 29.02 })));
    await assertFails(setDoc(ref, msg('banu', { lat: '40.99', lng: 29.02 })));
    await assertFails(setDoc(ref, msg('banu', { alt: 10 })));
    const { name: _n, ...noName } = msg('banu');
    await assertFails(setDoc(ref, noName));
    const { expireAt: _e, ...noExpire } = msg('banu', { text: 'x'.repeat(500) });
    await assertSucceeds(setDoc(ref, noExpire));
    await assertFails(updateDoc(ref, { text: 'değişti' }));
  });

  test('konum kartı (D127): enlem + boylam, davetliler okur', async () => {
    const ref = doc(db('banu'), 'meetups/m1/messages/loc');
    await assertSucceeds(setDoc(ref, msg('banu', { text: '📍 Konumum', lat: 40.98761, lng: 29.02872 })));
    const got = await assertSucceeds(getDoc(doc(db('ali'), 'meetups/m1/messages/loc')));
    assert.equal(got.data().lat, 40.98761);
    await assertFails(getDoc(doc(db('dila'), 'meetups/m1/messages/loc')));
  });

  test('buluşma bitince ya da süresi dolunca yazılmaz', async () => {
    const ref = doc(db('ali'), 'meetups/m1/messages/a1');
    await seed((f) => updateDoc(doc(f, 'meetups/m1'), { active: false }));
    await assertFails(setDoc(ref, msg('ali')));
    await seed((f) => updateDoc(doc(f, 'meetups/m1'), {
      active: true, expiresAt: Timestamp.fromMillis(Date.now() - 1000),
    }));
    await assertFails(setDoc(ref, msg('ali')));
    // Okuma sürüyor (geçmiş görünür).
    await assertSucceeds(getDocs(collection(db('ali'), 'meetups/m1/messages')));
  });

  test('gönderen kendi mesajını, sahibi hepsini siler; başkası silemez', async () => {
    await assertSucceeds(setDoc(doc(db('banu'), 'meetups/m1/messages/b1'), msg('banu')));
    await assertSucceeds(setDoc(doc(db('banu'), 'meetups/m1/messages/b2'), msg('banu')));
    await assertSucceeds(setDoc(doc(db('ali'), 'meetups/m1/messages/a1'), msg('ali')));
    await assertFails(deleteDoc(doc(db('banu'), 'meetups/m1/messages/a1')));
    await assertFails(deleteDoc(doc(db('cem'), 'meetups/m1/messages/b1')));
    await assertSucceeds(deleteDoc(doc(db('banu'), 'meetups/m1/messages/b1')));
    await assertSucceeds(deleteDoc(doc(db('ali'), 'meetups/m1/messages/b2')));
    // Buluşma silinmiş olsa da gönderen kendi mesajını siler (hesap silme).
    await assertSucceeds(setDoc(doc(db('banu'), 'meetups/m1/messages/b3'), msg('banu')));
    await seed((f) => deleteDoc(doc(f, 'meetups/m1')));
    await assertSucceeds(deleteDoc(doc(db('banu'), 'meetups/m1/messages/b3')));
  });
});

describe('buluşmaya varış ve yarış modu (D67)', () => {
  const arrive = (uid, id = 'r1', at = serverTimestamp()) =>
    updateDoc(doc(db(uid), `meetups/${id}`), { [`arrivals.${uid}`]: at });

  beforeEach(async () => {
    // Eski belge biçimi: arrivals alanı yok.
    await seed((f) => setDoc(doc(f, 'meetups/r1'), meetup('ali', ['ali', 'banu', 'cem'])));
  });

  test('yarış modu ve boş varış listesiyle oluşturulur; başka değer olmaz', async () => {
    const ok = meetup('ali', ['ali', 'cem']);
    await assertSucceeds(setDoc(doc(db('ali'), 'meetups/r2'), { ...ok, race: true, arrivals: {} }));
    await assertSucceeds(setDoc(doc(db('ali'), 'meetups/r3'), { ...ok, race: false }));
    await assertFails(setDoc(doc(db('ali'), 'meetups/r4'), { ...ok, race: 'evet' }));
    await assertFails(setDoc(doc(db('ali'), 'meetups/r4'), { ...ok, arrivals: { ali: Timestamp.now() } }));
    await assertFails(setDoc(doc(db('ali'), 'meetups/r4'), { ...ok, arrivals: 'yok' }));
    // Yarış modu sonradan açılıp kapatılamaz.
    await assertFails(updateDoc(doc(db('ali'), 'meetups/r2'), { race: false }));
  });

  test('ileri saatli buluşma: başlangıç gelecekte ve bitişten önce; sonradan değişmez (D153)', async () => {
    const ok = meetup('ali', ['ali', 'cem']);
    const inMs = (ms) => Timestamp.fromMillis(Date.now() + ms);
    await assertSucceeds(setDoc(doc(db('ali'), 'meetups/s1'), {
      ...ok, startsAt: inMs(1800e3), expiresAt: inMs(3 * 3600e3),
    }));
    // Geçmişte, bitişten sonra ya da zaman olmayan başlangıç olmaz.
    await assertFails(setDoc(doc(db('ali'), 'meetups/s2'), { ...ok, startsAt: inMs(-600e3) }));
    await assertFails(setDoc(doc(db('ali'), 'meetups/s2'), {
      ...ok, startsAt: inMs(5 * 3600e3), expiresAt: inMs(3600e3),
    }));
    await assertFails(setDoc(doc(db('ali'), 'meetups/s2'), { ...ok, startsAt: '19:00' }));
    await assertFails(updateDoc(doc(db('ali'), 'meetups/s1'), { startsAt: inMs(7200e3) }));
  });

  test('yalnız kabul eden kendi varışını, bir kez ve sunucu saatiyle yazar', async () => {
    // Davetli (henüz kabul etmedi) varış yazamaz.
    await assertFails(arrive('banu'));
    await assertSucceeds(updateDoc(doc(db('banu'), 'meetups/r1'), { 'participants.banu': 'accepted' }));
    // Kendi saatini yazamaz (sıralamayı öne çekmek için).
    await assertFails(arrive('banu', 'r1', Timestamp.fromMillis(Date.now() - 600e3)));
    // Başkasını "vardı" yapamaz.
    await assertFails(updateDoc(doc(db('banu'), 'meetups/r1'), { 'arrivals.ali': serverTimestamp() }));
    await assertSucceeds(arrive('banu'));
    // İkinci kez yazamaz, silemez.
    await assertFails(arrive('banu'));
    await assertFails(updateDoc(doc(db('banu'), 'meetups/r1'), { 'arrivals.banu': deleteField() }));
    // Sahibi zaten kabul etmiş sayılır; başkasının varışını silemez.
    await assertFails(updateDoc(doc(db('ali'), 'meetups/r1'), { 'arrivals.banu': deleteField() }));
    await assertSucceeds(arrive('ali'));
    // Gelmeyen varış yazamaz.
    await assertSucceeds(updateDoc(doc(db('cem'), 'meetups/r1'), { 'participants.cem': 'declined' }));
    await assertFails(arrive('cem'));
    // İlerleme yazımı varışla birlikte de, ayrı da olur.
    await assertSucceeds(updateDoc(doc(db('banu'), 'meetups/r1'), {
      'progress.banu': { distanceM: 0, etaS: 0, updatedAt: serverTimestamp(), arrived: true },
    }));
  });

  test('biten ya da süresi dolan buluşmaya varış yazılmaz', async () => {
    await seed(async (f) => {
      await setDoc(doc(f, 'meetups/r5'), { ...meetup('ali', ['ali', 'banu']), active: false });
      await setDoc(doc(f, 'meetups/r6'), {
        ...meetup('ali', ['ali', 'banu']), expiresAt: Timestamp.fromMillis(Date.now() - 1000),
      });
    });
    await assertFails(arrive('ali', 'r5'));
    await assertFails(arrive('ali', 'r6'));
  });

  test('ayrılan kendi varışını da siler, başkasınınkine dokunamaz', async () => {
    await seed((f) => setDoc(doc(f, 'meetups/r7'), {
      ...meetup('ali', ['ali', 'banu', 'cem']),
      participants: { ali: 'accepted', banu: 'accepted', cem: 'accepted' },
      arrivals: { banu: Timestamp.now(), cem: Timestamp.now() },
    }));
    const leave = { invitees: arrayRemove('banu'), 'participants.banu': deleteField(), 'progress.banu': deleteField() };
    await assertFails(updateDoc(doc(db('banu'), 'meetups/r7'), leave));
    await assertFails(updateDoc(doc(db('banu'), 'meetups/r7'), {
      ...leave, 'arrivals.banu': deleteField(), 'arrivals.cem': deleteField(),
    }));
    await assertSucceeds(updateDoc(doc(db('banu'), 'meetups/r7'), { ...leave, 'arrivals.banu': deleteField() }));
  });
});

describe('uygulama ayarı: en düşük sürüm (D69)', () => {
  test('herkes okur (girişten önce de), kimse yazamaz', async () => {
    await seed((f) => setDoc(doc(f, 'config/app'), { minBuild: 5 }));
    await assertSucceeds(getDoc(doc(anon(), 'config/app')));
    await assertSucceeds(getDoc(doc(db('ali'), 'config/app')));
    await assertFails(setDoc(doc(db('ali'), 'config/app'), { minBuild: 1 }));
    await assertFails(updateDoc(doc(db('ali'), 'config/app'), { minBuild: 1 }));
    await assertFails(deleteDoc(doc(db('ali'), 'config/app')));
    await assertFails(setDoc(doc(anon(), 'config/other'), { x: 1 }));
  });
});

describe('durumlar (D53)', () => {
  const status = (extra = {}) => ({
    emoji: '📖', preset: 'reading', hours: 3, updatedAt: serverTimestamp(),
    expireAt: Timestamp.fromMillis(Date.now() + 4 * 3600e3), ...extra,
  });

  test('konumu görebilen arkadaş okur; paylaşım kapalıysa ve yabancıysa okuyamaz', async () => {
    await seed((f) => setDoc(doc(f, 'statuses/ali'), { emoji: '📖', preset: 'reading', hours: 1, updatedAt: Timestamp.now() }));
    await makeFriends('ali', 'banu');
    await makeFriends('ali', 'cem', { aShares: false });
    await assertSucceeds(getDoc(doc(db('ali'), 'statuses/ali')));
    await assertSucceeds(getDoc(doc(db('banu'), 'statuses/ali')));
    await assertFails(getDoc(doc(db('cem'), 'statuses/ali')));
    await assertFails(getDoc(doc(db('dila'), 'statuses/ali')));
    await assertFails(getDoc(doc(anon(), 'statuses/ali')));
    await assertFails(getDocs(collection(db('banu'), 'statuses')));
  });

  test('"durumumu görmesin" denen arkadaş okuyamaz ve yanıtlayamaz (D136)', async () => {
    await seed((f) => setDoc(doc(f, 'statuses/ali'), { emoji: '🙋', preset: 'available', hours: 2, updatedAt: Timestamp.now() }));
    await makeFriends('ali', 'banu');
    await makeFriends('ali', 'cem');
    // Yalnız sahibi kendi tarafında işaretler; işaret yalnız doğru/yanlış.
    await assertFails(updateDoc(doc(db('banu'), 'users/ali/friends/banu'), { noStatus: false }));
    await assertFails(updateDoc(doc(db('ali'), 'users/ali/friends/banu'), { noStatus: 'evet' }));
    await assertSucceeds(updateDoc(doc(db('ali'), 'users/ali/friends/banu'), { noStatus: true }));
    await assertFails(getDoc(doc(db('banu'), 'statuses/ali')));
    await assertSucceeds(getDoc(doc(db('cem'), 'statuses/ali')));
    // Konum paylaşımı sürer: işaret yalnız durumu gizler.
    await assertSucceeds(getDoc(doc(db('banu'), 'users/ali/friends/banu')));
    let at;
    await seed(async (f) => { at = (await getDoc(doc(f, 'statuses/ali'))).data().updatedAt; });
    const reply = { kind: 'coming', statusAt: at, createdAt: serverTimestamp() };
    await assertFails(setDoc(doc(db('banu'), 'statuses/ali/replies/banu'), reply));
    await assertSucceeds(setDoc(doc(db('cem'), 'statuses/ali/replies/cem'), reply));
    // Geri açınca yine görür.
    await assertSucceeds(updateDoc(doc(db('ali'), 'users/ali/friends/banu'), { noStatus: false }));
    await assertSucceeds(getDoc(doc(db('banu'), 'statuses/ali')));
    await assertSucceeds(setDoc(doc(db('banu'), 'statuses/ali/replies/banu'), reply));
  });

  test('yalnız kendi durumunu yazar ve siler', async () => {
    await makeFriends('ali', 'banu');
    await assertSucceeds(setDoc(doc(db('ali'), 'statuses/ali'), status()));
    await assertFails(setDoc(doc(db('banu'), 'statuses/ali'), status()));
    await assertFails(deleteDoc(doc(db('banu'), 'statuses/ali')));
    await assertSucceeds(deleteDoc(doc(db('ali'), 'statuses/ali')));
  });

  test('kendi metni ya da hazır durum; alanlar ve süre denetlenir', async () => {
    const ref = doc(db('ali'), 'statuses/ali');
    const { preset: _p, ...noPreset } = status();
    await assertSucceeds(setDoc(ref, { ...noPreset, emoji: '💬', text: 'Moda sahilinde gün batımı' }));
    await assertSucceeds(setDoc(ref, status({ preset: 'available', emoji: '🙋', hours: 24 })));
    await assertFails(setDoc(ref, noPreset)); // ne hazır durum ne metin
    await assertFails(setDoc(ref, { ...noPreset, text: '' }));
    await assertFails(setDoc(ref, status({ text: 'x'.repeat(81) })));
    await assertFails(setDoc(ref, status({ preset: 'party' })));
    await assertFails(setDoc(ref, status({ emoji: '' })));
    await assertFails(setDoc(ref, status({ emoji: 'x'.repeat(17) })));
    await assertFails(setDoc(ref, status({ hours: 0 })));
    await assertFails(setDoc(ref, status({ hours: 25 })));
    await assertFails(setDoc(ref, status({ hours: 1.5 })));
    // Süre sunucu saatinden: istemci zamanı kabul edilmez.
    await assertFails(setDoc(ref, status({ updatedAt: Timestamp.now() })));
    await assertFails(setDoc(ref, status({ expireAt: 'yarın' })));
    await assertFails(setDoc(ref, status({ lat: 40.99 })));
  });
});

describe('durum yanıtları: "Geliyorum 👋" (D65)', () => {
  const hoursAgo = (h) => Timestamp.fromMillis(Date.now() - h * 3600e3);
  const setStatus = (uid, extra = {}) => seed((f) => setDoc(doc(f, `statuses/${uid}`), {
    emoji: '🙋', preset: 'available', hours: 2, updatedAt: hoursAgo(0.5), ...extra,
  }));
  const statusAt = async (uid) => {
    let at;
    await seed(async (f) => { at = (await getDoc(doc(f, `statuses/${uid}`))).data().updatedAt; });
    return at;
  };
  const reply = (at, extra = {}) => ({
    kind: 'coming', statusAt: at, createdAt: serverTimestamp(),
    expireAt: Timestamp.fromMillis(Date.now() + 3 * 3600e3), ...extra,
  });

  test('durumu görebilen arkadaş yanıtlar; sahibi hepsini, yanıtlayan kendininkini okur', async () => {
    await setStatus('ali');
    await makeFriends('ali', 'banu');
    await makeFriends('ali', 'cem', { aShares: false });
    const at = await statusAt('ali');
    await assertSucceeds(setDoc(doc(db('banu'), 'statuses/ali/replies/banu'), reply(at)));
    const all = await assertSucceeds(getDocs(collection(db('ali'), 'statuses/ali/replies')));
    assert.equal(all.size, 1);
    await assertSucceeds(getDoc(doc(db('banu'), 'statuses/ali/replies/banu')));
    await assertFails(getDocs(collection(db('banu'), 'statuses/ali/replies')));
    await assertFails(getDoc(doc(db('cem'), 'statuses/ali/replies/banu')));
    await assertFails(getDoc(doc(anon(), 'statuses/ali/replies/banu')));
    // Durumu göremeyen arkadaş, yabancı, başkası adına ve kendi durumuna yanıt olmaz.
    await assertFails(setDoc(doc(db('cem'), 'statuses/ali/replies/cem'), reply(at)));
    await assertFails(setDoc(doc(db('dila'), 'statuses/ali/replies/dila'), reply(at)));
    await assertFails(setDoc(doc(db('banu'), 'statuses/ali/replies/cem'), reply(at)));
    await assertFails(setDoc(doc(db('ali'), 'statuses/ali/replies/ali'), reply(at)));
  });

  test('yalnız süresi dolmamış "Müsaitim" durumuna ve o duruma bağlı; alanlar denetlenir', async () => {
    await makeFriends('ali', 'banu');
    const ref = doc(db('banu'), 'statuses/ali/replies/banu');
    await assertFails(setDoc(ref, reply(hoursAgo(0.5)))); // durum yok
    await setStatus('ali', { preset: 'reading', emoji: '📖' });
    await assertFails(setDoc(ref, reply(await statusAt('ali'))));
    await setStatus('ali', { updatedAt: hoursAgo(3) }); // 2 saatlikti, bitti
    await assertFails(setDoc(ref, reply(await statusAt('ali'))));
    await setStatus('ali');
    const at = await statusAt('ali');
    await assertFails(setDoc(ref, reply(Timestamp.fromMillis(at.toMillis() - 1000)))); // eski durum
    await assertFails(setDoc(ref, reply(at, { kind: 'maybe' })));
    await assertFails(setDoc(ref, reply(at, { note: 'beş dakikaya oradayım' })));
    await assertFails(setDoc(ref, reply(at, { createdAt: Timestamp.now() })));
    await assertFails(setDoc(ref, reply(at, { expireAt: 'yarın' })));
    const { expireAt: _e, ...noExpire } = reply(at);
    await assertSucceeds(setDoc(ref, noExpire));
    // "Müsaitim"e "Ben de" olmaz (D118).
    await assertFails(setDoc(ref, reply(at, { kind: 'metoo' })));
  });

  test('"Ben de" (D118): Müsaitim ve Yalnız kalmak istiyorum dışındaki etkin duruma', async () => {
    await makeFriends('ali', 'banu');
    const ref = doc(db('banu'), 'statuses/ali/replies/banu');
    const metoo = (at, extra = {}) => reply(at, { kind: 'metoo', ...extra });
    await assertFails(setDoc(ref, metoo(hoursAgo(0.5)))); // durum yok
    await setStatus('ali', { preset: 'coffee', emoji: '☕' });
    let at = await statusAt('ali');
    await assertFails(setDoc(ref, reply(at))); // "Geliyorum" yalnız Müsaitim'e
    await assertSucceeds(setDoc(ref, metoo(at)));
    await assertSucceeds(getDoc(doc(db('ali'), 'statuses/ali/replies/banu')));
    // Kendi metniyle (hazır durum yok) olur.
    const { preset: _p, ...custom } = { emoji: '🎸', text: 'prova', hours: 2, updatedAt: hoursAgo(0.5) };
    await seed((f) => setDoc(doc(f, 'statuses/ali'), custom));
    await assertSucceeds(setDoc(ref, metoo(await statusAt('ali'))));
    // Yalnız kalmak isteyene, bitmiş duruma ve eski duruma olmaz.
    await setStatus('ali', { preset: 'alone', emoji: '🎧' });
    await assertFails(setDoc(ref, metoo(await statusAt('ali'))));
    await setStatus('ali', { preset: 'reading', emoji: '📖', updatedAt: hoursAgo(3) });
    await assertFails(setDoc(ref, metoo(await statusAt('ali'))));
    await setStatus('ali', { preset: 'reading', emoji: '📖' });
    at = await statusAt('ali');
    await assertFails(setDoc(ref, metoo(Timestamp.fromMillis(at.toMillis() - 1000))));
    await assertFails(setDoc(ref, metoo(at, { emoji: '☕' })));
    await assertSucceeds(setDoc(ref, metoo(at)));
  });

  test('yanıtlayan geri alır, sahibi temizler; başkası silemez', async () => {
    await setStatus('ali');
    await makeFriends('ali', 'banu');
    await makeFriends('ali', 'cem');
    const at = await statusAt('ali');
    await assertSucceeds(setDoc(doc(db('banu'), 'statuses/ali/replies/banu'), reply(at)));
    await assertSucceeds(setDoc(doc(db('cem'), 'statuses/ali/replies/cem'), reply(at)));
    await assertFails(deleteDoc(doc(db('cem'), 'statuses/ali/replies/banu')));
    await assertSucceeds(deleteDoc(doc(db('banu'), 'statuses/ali/replies/banu')));
    await assertSucceeds(deleteDoc(doc(db('ali'), 'statuses/ali/replies/cem')));
  });
});

describe('dürtmeler: hızlı tepkiler (D109)', () => {
  const poke = (extra = {}) => ({
    emoji: '👋', createdAt: serverTimestamp(),
    expireAt: Timestamp.fromMillis(Date.now() + 24 * 3600e3), ...extra,
  });

  test('yalnız arkadaş gönderir; alıcı hepsini, gönderen kendininkini okur', async () => {
    await makeFriends('ali', 'banu');
    await makeFriends('ali', 'cem', { aShares: false, bShares: false });
    await assertSucceeds(setDoc(doc(db('banu'), 'users/ali/pokes/banu'), poke()));
    // Konum paylaşımı kapalı arkadaş da dürtebilir (tepkide konum yok).
    await assertSucceeds(setDoc(doc(db('cem'), 'users/ali/pokes/cem'), poke({ emoji: '🔥' })));
    const all = await assertSucceeds(getDocs(collection(db('ali'), 'users/ali/pokes')));
    assert.equal(all.size, 2);
    await assertSucceeds(getDoc(doc(db('banu'), 'users/ali/pokes/banu')));
    await assertFails(getDocs(collection(db('banu'), 'users/ali/pokes')));
    await assertFails(getDoc(doc(db('cem'), 'users/ali/pokes/banu')));
    // Yabancı, başkası adına, kendine dürt olmaz.
    await assertFails(setDoc(doc(db('dila'), 'users/ali/pokes/dila'), poke()));
    await assertFails(setDoc(doc(db('banu'), 'users/ali/pokes/cem'), poke()));
    await assertFails(setDoc(doc(db('ali'), 'users/ali/pokes/ali'), poke()));
  });

  test('alanlar denetlenir: listedeki emoji, sunucu zamanı, metin yok', async () => {
    await makeFriends('ali', 'banu');
    const ref = doc(db('banu'), 'users/ali/pokes/banu');
    await assertFails(setDoc(ref, poke({ emoji: '💩' })));
    await assertFails(setDoc(ref, poke({ emoji: 'merhaba' })));
    await assertFails(setDoc(ref, poke({ note: 'neredesin?' })));
    await assertFails(setDoc(ref, poke({ createdAt: Timestamp.now() })));
    await assertFails(setDoc(ref, poke({ expireAt: 'yarın' })));
    const { emoji: _x, ...noEmoji } = poke();
    await assertFails(setDoc(ref, noEmoji));
    for (const emoji of ['👋', '❤️', '😂', '🔥', '🤗']) {
      await clearPoke();
      await assertSucceeds(setDoc(ref, poke({ emoji })));
    }
    await clearPoke();
    const { expireAt: _e, ...noExpire } = poke();
    await assertSucceeds(setDoc(ref, noExpire));

    async function clearPoke() {
      await seed((f) => deleteDoc(doc(f, 'users/ali/pokes/banu')));
    }
  });

  test('aynı kişiye en sık 10 sn\'de bir; süre geçince üstüne yazılır', async () => {
    await makeFriends('ali', 'banu');
    const ref = doc(db('banu'), 'users/ali/pokes/banu');
    await assertSucceeds(setDoc(ref, poke()));
    await assertFails(setDoc(ref, poke({ emoji: '❤️' })));
    // Önceki tepki 11 sn önceymiş gibi.
    await seed((f) => updateDoc(doc(f, 'users/ali/pokes/banu'), {
      createdAt: Timestamp.fromMillis(Date.now() - 11e3),
    }));
    await assertSucceeds(setDoc(ref, poke({ emoji: '❤️' })));
    const got = await assertSucceeds(getDoc(doc(db('ali'), 'users/ali/pokes/banu')));
    assert.equal(got.data().emoji, '❤️');
  });

  test('engellenen (arkadaşlığı silinen) dürtemez; alıcı ve gönderen siler, başkası silemez', async () => {
    await makeFriends('ali', 'banu');
    await makeFriends('ali', 'cem');
    await assertSucceeds(setDoc(doc(db('banu'), 'users/ali/pokes/banu'), poke()));
    await assertSucceeds(setDoc(doc(db('cem'), 'users/ali/pokes/cem'), poke()));
    await assertFails(deleteDoc(doc(db('cem'), 'users/ali/pokes/banu')));
    await assertSucceeds(deleteDoc(doc(db('banu'), 'users/ali/pokes/banu')));
    await assertSucceeds(deleteDoc(doc(db('ali'), 'users/ali/pokes/cem')));
    // Ali Cem'i engelledi: arkadaşlık iki taraftan silinir (D43).
    await seed(async (f) => {
      await deleteDoc(doc(f, 'users/ali/friends/cem'));
      await deleteDoc(doc(f, 'users/cem/friends/ali'));
      await setDoc(doc(f, 'users/ali/blocked/cem'), { createdAt: Timestamp.now() });
    });
    await assertFails(setDoc(doc(db('cem'), 'users/ali/pokes/cem'), poke()));
  });
});

describe('davet bağlantıları (D63)', () => {
  const inHours = (h) => Timestamp.fromMillis(Date.now() + h * 3600 * 1000);
  const invite = (owner, extra = {}) => ({
    ownerUid: owner, ownerName: 'Ali', createdAt: serverTimestamp(), expiresAt: inHours(48), ...extra,
  });

  test('sahibi oluşturur; başkası adına, yanlış kodla, uzun süreyle ya da ek alanla olmaz', async () => {
    const ali = db('ali');
    await assertSucceeds(setDoc(doc(ali, 'invites/AbCdEf2345'), invite('ali')));
    await assertFails(setDoc(doc(ali, 'invites/AbCdEf2346'), invite('banu')));
    await assertFails(setDoc(doc(ali, 'invites/kisa'), invite('ali')));
    await assertFails(setDoc(doc(ali, 'invites/AbCdEf-345'), invite('ali')));
    await assertFails(setDoc(doc(ali, 'invites/AbCdEf2347'), invite('ali', { expiresAt: inHours(24 * 7) })));
    await assertFails(setDoc(doc(ali, 'invites/AbCdEf2348'), invite('ali', { expiresAt: inHours(-1) })));
    await assertFails(setDoc(doc(ali, 'invites/AbCdEf2349'), invite('ali', { uses: 0 })));
    await assertFails(setDoc(doc(ali, 'invites/AbCdEf2350'), invite('ali', { ownerName: '' })));
    await assertFails(setDoc(doc(ali, 'invites/AbCdEf2351'), invite('ali', { createdAt: Timestamp.now() })));
    await assertFails(setDoc(doc(anon(), 'invites/AbCdEf2352'), invite('ali')));
  });

  test('kodu bilen giriş yapmış herkes okur; listeleme yalnız sahibine; değiştirilemez', async () => {
    await assertSucceeds(setDoc(doc(db('ali'), 'invites/AbCdEf2345'), invite('ali')));
    const got = await assertSucceeds(getDoc(doc(db('banu'), 'invites/AbCdEf2345')));
    assert.equal(got.data().ownerUid, 'ali');
    await assertFails(getDoc(doc(anon(), 'invites/AbCdEf2345')));
    await assertFails(getDocs(collection(db('banu'), 'invites')));
    await assertFails(getDocs(query(collection(db('banu'), 'invites'), where('ownerUid', '==', 'ali'))));
    const mine = await assertSucceeds(getDocs(query(collection(db('ali'), 'invites'), where('ownerUid', '==', 'ali'))));
    assert.equal(mine.size, 1);
    await assertFails(updateDoc(doc(db('ali'), 'invites/AbCdEf2345'), { ownerName: 'Başka' }));
    await assertFails(deleteDoc(doc(db('banu'), 'invites/AbCdEf2345')));
    await assertSucceeds(deleteDoc(doc(db('ali'), 'invites/AbCdEf2345')));
  });

  test('bağlantıyı açan sahibine istek gönderir (arkadaş yapmaz); engellendiyse gönderemez', async () => {
    await assertSucceeds(setDoc(doc(db('ali'), 'invites/AbCdEf2345'), invite('ali')));
    const banu = db('banu');
    const inv = (await getDoc(doc(banu, 'invites/AbCdEf2345'))).data();
    await assertSucceeds(setDoc(doc(banu, `friendRequests/banu_${inv.ownerUid}`), {
      from: 'banu', to: inv.ownerUid, fromName: 'Banu', toName: inv.ownerName, createdAt: serverTimestamp(),
    }));
    // Bağlantı, sahibinin arkadaş listesine yazma hakkı vermez.
    await assertFails(setDoc(doc(banu, 'users/ali/friends/banu'), { since: serverTimestamp(), shareLocation: true }));
    await seed(async (f) => setDoc(doc(f, 'users/ali/blocked/cem'), { createdAt: Timestamp.now() }));
    await assertFails(setDoc(doc(db('cem'), 'friendRequests/cem_ali'), {
      from: 'cem', to: 'ali', fromName: 'Cem', createdAt: serverTimestamp(),
    }));
  });
});

describe('hesabı silme', () => {
  test('kişi kendi izini baştan sona silebilir (uygulamadaki sırayla)', async () => {
    const banu = { phone_number: '+905551112233' };
    await makeFriends('ali', 'banu');
    await makeFriends('banu', 'cem');
    await seed(async (f) => {
      await setDoc(doc(f, 'locations/banu'), loc());
      await setDoc(doc(f, 'approxLocations/banu'), { lat: 41.005, lng: 29.006, updatedAt: Timestamp.now() });
      await setDoc(doc(f, 'statuses/banu'), { emoji: '📚', preset: 'studying', hours: 3, updatedAt: Timestamp.now() });
      await setDoc(doc(f, 'statuses/banu/replies/cem'), { kind: 'coming', statusAt: Timestamp.now(), createdAt: Timestamp.now() });
      await setDoc(doc(f, 'statuses/ali/replies/banu'), { kind: 'coming', statusAt: Timestamp.now(), createdAt: Timestamp.now() });
      await setDoc(doc(f, 'friendRequests/banu_x'), { from: 'banu', to: 'x', fromName: 'Banu' });
      await setDoc(doc(f, 'friendRequests/y_banu'), { from: 'y', to: 'banu', fromName: 'Y' });
      await setDoc(doc(f, 'meetups/own'), meetup('banu', ['banu', 'ali']));
      await setDoc(doc(f, 'meetups/inv'), {
        ...meetup('cem', ['cem', 'banu']),
        participants: { cem: 'accepted', banu: 'accepted' },
        arrivals: { banu: Timestamp.now() },
      });
      await setDoc(doc(f, `lookup/${phoneKey('+905551112233')}`), { uid: 'banu' });
      await setDoc(doc(f, 'users/banu/private/consent'), { version: 1, locale: 'tr', ageConfirmed: true });
      await setDoc(doc(f, 'users/banu/blocked/x'), { createdAt: Timestamp.now() });
      await setDoc(doc(f, 'reports/rb'), { from: 'banu', target: 'x', reason: 'spam' });
      await setDoc(doc(f, 'reports/rx'), { from: 'x', target: 'banu', reason: 'spam' });
      await setDoc(doc(f, 'invites/Banu234567'), { ownerUid: 'banu', ownerName: 'Banu', expiresAt: Timestamp.now() });
      await setDoc(doc(f, 'invites/Cem2345678'), { ownerUid: 'cem', ownerName: 'Cem', expiresAt: Timestamp.now() });
      await setDoc(doc(f, 'users/banu/pokes/cem'), { emoji: '👋', createdAt: Timestamp.now() });
      await setDoc(doc(f, 'users/ali/pokes/banu'), { emoji: '🔥', createdAt: Timestamp.now() });
    });
    const f = db('banu', banu);
    // 1) konum
    await assertSucceeds(deleteDoc(doc(f, 'locations/banu')));
    await assertSucceeds(deleteDoc(doc(f, 'approxLocations/banu')));
    const replies = await assertSucceeds(getDocs(collection(f, 'statuses/banu/replies')));
    for (const d of replies.docs) await assertSucceeds(deleteDoc(d.ref));
    await assertSucceeds(deleteDoc(doc(f, 'statuses/banu')));
    // 2) arkadaşlıklar (iki taraf) ve arkadaşların durumuna verdiğim yanıtlar
    const friends = await assertSucceeds(getDocs(collection(f, 'users/banu/friends')));
    const b = writeBatch(f);
    for (const d of friends.docs) {
      b.delete(doc(f, `statuses/${d.id}/replies/banu`));
      b.delete(doc(f, `users/${d.id}/pokes/banu`));
      b.delete(doc(f, `users/banu/friends/${d.id}`));
      b.delete(doc(f, `users/${d.id}/friends/banu`));
    }
    await assertSucceeds(b.commit());
    // 3) istekler
    for (const field of ['from', 'to']) {
      const q = await assertSucceeds(getDocs(query(collection(f, 'friendRequests'), where(field, '==', 'banu'))));
      for (const d of q.docs) await assertSucceeds(deleteDoc(d.ref));
    }
    // 4) buluşmalar: sahibi olduğu silinir, davetli olduğundan ayrılır
    const ms = await assertSucceeds(getDocs(query(collection(f, 'meetups'), where('invitees', 'array-contains', 'banu'))));
    assert.equal(ms.size, 2);
    for (const d of ms.docs) {
      if (d.data().ownerId === 'banu') await assertSucceeds(deleteDoc(d.ref));
      else await assertSucceeds(updateDoc(d.ref, {
        invitees: arrayRemove('banu'), 'participants.banu': deleteField(), 'progress.banu': deleteField(),
        'arrivals.banu': deleteField(),
      }));
    }
    // 5) arama kaydı, rıza kaydı ve profil
    await assertSucceeds(deleteDoc(doc(f, `lookup/${phoneKey('+905551112233')}`)));
    await assertSucceeds(deleteDoc(doc(f, 'users/banu/private/consent')));
    const pokes = await assertSucceeds(getDocs(collection(f, 'users/banu/pokes')));
    for (const d of pokes.docs) await assertSucceeds(deleteDoc(d.ref));
    const blocked = await assertSucceeds(getDocs(collection(f, 'users/banu/blocked')));
    for (const d of blocked.docs) await assertSucceeds(deleteDoc(d.ref));
    const reports = await assertSucceeds(getDocs(query(collection(f, 'reports'), where('from', '==', 'banu'))));
    for (const d of reports.docs) await assertSucceeds(deleteDoc(d.ref));
    const invites = await assertSucceeds(getDocs(query(collection(f, 'invites'), where('ownerUid', '==', 'banu'))));
    assert.equal(invites.size, 1);
    for (const d of invites.docs) await assertSucceeds(deleteDoc(d.ref));
    await assertSucceeds(deleteDoc(doc(f, 'users/banu')));

    await env.withSecurityRulesDisabled(async (ctx) => {
      const a = ctx.firestore();
      for (const p of ['users/banu', 'locations/banu', 'approxLocations/banu', 'statuses/banu', 'users/ali/friends/banu', 'users/cem/friends/banu',
        'friendRequests/banu_x', 'friendRequests/y_banu', 'meetups/own', `lookup/${phoneKey('+905551112233')}`,
        'users/banu/private/consent', 'users/banu/blocked/x', 'reports/rb', 'invites/Banu234567',
        'statuses/banu/replies/cem', 'statuses/ali/replies/banu',
        'users/banu/pokes/cem', 'users/ali/pokes/banu']) {
        assert.equal((await getDoc(doc(a, p))).exists(), false, p);
      }
      // Başkasının şikâyeti (hakkında olsa da) kalır: kötüye kullanım incelemesi.
      assert.equal((await getDoc(doc(a, 'reports/rx'))).exists(), true);
      assert.equal((await getDoc(doc(a, 'invites/Cem2345678'))).exists(), true);
      const inv = (await getDoc(doc(a, 'meetups/inv'))).data();
      assert.deepEqual(inv.invitees, ['cem']);
      assert.equal('banu' in inv.participants, false);
      assert.equal('banu' in inv.arrivals, false);
    });
  });
});

// Kural kapsam raporunda (D102) `signedIn()` çoğu yolda hep "doğru" çıkıyordu:
// giriş yapmamış istemci yalnız konumda denenmişti. Her yol için önce giriş
// yapmamış istemci denenir (reddedilmeli), sonra aynı işlem asıl sahibiyle
// (geçmeli): ret verinin biçiminden değil, kimlikten gelsin.
describe('giriş yapmamış istemci (D102)', () => {
  const aliMail = { email: 'ali@x.com', email_verified: true };
  const later = (h) => Timestamp.fromMillis(Date.now() + h * 3600e3);

  test('hiçbir yola yazamaz, okuyamaz, silemez; yalnız uygulama ayarını okur', async () => {
    await makeFriends('ali', 'banu');
    const a = anon();
    const steps = [
      ['users/ali', { displayName: 'Ali' }, db('ali')],
      ['users/ali/private/consent', {
        version: 3, acceptedAt: serverTimestamp(), locale: 'tr', ageConfirmed: true, termsAccepted: true,
      }, db('ali')],
      [`lookup/${emailKey('ali@x.com')}`, { uid: 'ali' }, db('ali', aliMail)],
      ['friendRequests/ali_cem', { from: 'ali', to: 'cem', fromName: 'Ali', createdAt: serverTimestamp() }, db('ali')],
      ['users/cem/friends/ali', { since: serverTimestamp(), shareLocation: true }, db('cem')],
      ['locations/banu', loc(), db('banu')],
      ['approxLocations/banu', { lat: 41.005, lng: 29.006, updatedAt: serverTimestamp() }, db('banu')],
      ['statuses/ali', {
        emoji: '🙋', preset: 'available', hours: 2, updatedAt: serverTimestamp(), expireAt: later(3),
      }, db('ali')],
      ['reports/r1', { from: 'ali', target: 'cem', reason: 'spam', createdAt: serverTimestamp() }, db('ali')],
      ['invites/AbCdEf2345', {
        ownerUid: 'ali', ownerName: 'Ali', createdAt: serverTimestamp(), expiresAt: later(48),
      }, db('ali')],
      ['meetups/m1', meetup('ali', ['ali', 'banu']), db('ali')],
      ['users/ali/pokes/banu', { emoji: '👋', createdAt: serverTimestamp(), expireAt: later(24) }, db('banu')],
      // En sonda: engel, sonraki istekleri (ali → cem) haklı olarak durdurur.
      ['users/ali/blocked/cem', { createdAt: serverTimestamp() }, db('ali')],
    ];
    for (const [path, data, owner] of steps) {
      await assertFails(setDoc(doc(a, path), data));
      await assertSucceeds(setDoc(doc(owner, path), data));
    }
    // Yanıt, yazıldığı andaki durum zamanına bağlı.
    let at;
    await seed(async (f) => { at = (await getDoc(doc(f, 'statuses/ali'))).data().updatedAt; });
    const reply = { kind: 'coming', statusAt: at, createdAt: serverTimestamp(), expireAt: later(3) };
    await assertFails(setDoc(doc(a, 'statuses/ali/replies/banu'), reply));
    await assertSucceeds(setDoc(doc(db('banu'), 'statuses/ali/replies/banu'), reply));

    for (const [path, , owner] of [...steps, ['statuses/ali/replies/banu', null, db('ali')]]) {
      await assertFails(getDoc(doc(a, path)));
      await assertSucceeds(getDoc(doc(owner, path)));
    }
    for (const path of ['users/ali', 'locations/banu', 'approxLocations/banu', 'statuses/ali', 'meetups/m1', 'invites/AbCdEf2345',
      'users/cem/friends/ali', 'friendRequests/ali_cem', `lookup/${emailKey('ali@x.com')}`,
      'statuses/ali/replies/banu', 'reports/r1', 'users/ali/blocked/cem', 'users/ali/private/consent',
      'users/ali/pokes/banu']) {
      await assertFails(deleteDoc(doc(a, path)));
    }
    // Sorgular: davetlerini, istekleri, şikâyetleri listeleyemez.
    await assertFails(getDocs(query(collection(a, 'invites'), where('ownerUid', '==', 'ali'))));
    await assertFails(getDocs(query(collection(a, 'friendRequests'), where('to', '==', 'cem'))));
    await assertFails(getDocs(query(collection(a, 'reports'), where('from', '==', 'ali'))));
    await assertFails(setDoc(doc(a, 'config/app'), { minBuild: 1 }));
    await assertSucceeds(getDoc(doc(a, 'config/app')));
  });

  test('kendisiyle arkadaşlık belgesi açamaz', async () => {
    await assertFails(setDoc(doc(db('ali'), 'users/ali/friends/ali'), { since: serverTimestamp(), shareLocation: true }));
  });

  test('konumda isteğe bağlı sayılar yazılmayabilir; yazılırsa sayı olmalı', async () => {
    const { accuracy, heading, speed, ...bare } = loc();
    await assertSucceeds(setDoc(doc(db('banu'), 'locations/banu'), bare));
    await assertFails(setDoc(doc(db('banu'), 'locations/banu'), { ...bare, speed: 'hızlı' }));
    await assertFails(setDoc(doc(db('banu'), 'locations/banu'), { ...bare, accuracy: '5' }));
  });
});

describe('birebir sohbet (D130)', () => {
  const week = () => Timestamp.fromMillis(Date.now() + 7 * 864e5);
  const dm = (from, to, extra = {}) => ({
    from,
    to,
    name: from,
    text: 'Selam',
    createdAt: serverTimestamp(),
    expireAt: week(),
    ...extra,
  });
  const thread = (from, extra = {}) => ({ at: serverTimestamp(), from, expireAt: week(), ...extra });
  const ab = 'chats/ali~banu/messages';

  test('yalnız iki arkadaş yazar ve okur; yol küçükten büyüğe', async () => {
    await makeFriends('ali', 'banu');
    await assertSucceeds(setDoc(doc(db('ali'), `${ab}/a1`), dm('ali', 'banu')));
    await assertSucceeds(setDoc(doc(db('banu'), `${ab}/b1`), dm('banu', 'ali')));
    await assertSucceeds(getDocs(collection(db('ali'), ab)));
    await assertSucceeds(getDocs(collection(db('banu'), ab)));
    // Üçüncü kişi ne okur ne yazar.
    await assertFails(getDocs(collection(db('cem'), ab)));
    await assertFails(getDoc(doc(db('cem'), `${ab}/a1`)));
    await assertFails(setDoc(doc(db('cem'), `${ab}/c1`), dm('cem', 'ali')));
    await assertFails(getDocs(collection(anon(), ab)));
    await assertFails(setDoc(doc(anon(), `${ab}/x`), dm('ali', 'banu')));
    // Yanlış biçimli sohbet kimliği.
    await assertFails(setDoc(doc(db('ali'), 'chats/ali/messages/x'), dm('ali', 'banu')));
    await assertFails(setDoc(doc(db('ali'), 'chats/banu~ali/messages/x'), dm('ali', 'banu')));
    // Arkadaş olmayanla sohbet açılamaz.
    await assertFails(setDoc(doc(db('cem'), 'chats/ali~cem/messages/x'), dm('cem', 'ali')));
  });

  test('mesaj alanları denetlenir; konum kartı enlem + boylam', async () => {
    await makeFriends('ali', 'banu');
    const put = (data) => setDoc(doc(db('ali'), `${ab}/x`), data);
    await assertFails(put({ ...dm('ali', 'banu'), extra: 1 }));
    const { expireAt, ...noExpire } = dm('ali', 'banu');
    await assertFails(put(noExpire));
    await assertFails(put(dm('banu', 'ali')));
    await assertFails(put(dm('ali', 'cem')));
    await assertFails(put(dm('ali', 'banu', { lng: 29 })));
    await assertFails(put(dm('ali', 'banu', { lat: 91, lng: 29 })));
    await assertFails(put(dm('ali', 'banu', { name: 'x'.repeat(61) })));
    await assertFails(put(dm('ali', 'banu', { text: 5 })));
    await assertFails(put(dm('ali', 'banu', { text: '' })));
    await assertFails(put(dm('ali', 'banu', { text: 'x'.repeat(501) })));
    await assertFails(put(dm('ali', 'banu', { createdAt: Timestamp.now() })));
    await assertFails(put(dm('ali', 'banu', { expireAt: 'yarın' })));
    await assertFails(put(dm('ali', 'banu', { expireAt: Timestamp.fromMillis(Date.now() + 30 * 864e5) })));
    await assertSucceeds(put(dm('ali', 'banu', { text: 'x'.repeat(500), lat: 40.99, lng: 29.03 })));
    const got = await assertSucceeds(getDoc(doc(db('banu'), `${ab}/x`)));
    assert.equal(got.data().lat, 40.99);
    // Düzenleme yok; yalnız gönderen siler.
    await assertFails(updateDoc(doc(db('ali'), `${ab}/x`), { text: 'değişti' }));
    await assertFails(deleteDoc(doc(db('banu'), `${ab}/x`)));
    await assertFails(deleteDoc(doc(anon(), `${ab}/x`)));
    await assertSucceeds(deleteDoc(doc(db('ali'), `${ab}/x`)));
  });

  test('arkadaşlık bitince sohbet kapanır; kendi mesajlarını bulup silebilir', async () => {
    await makeFriends('ali', 'banu');
    await assertSucceeds(setDoc(doc(db('ali'), `${ab}/a1`), dm('ali', 'banu')));
    await assertSucceeds(setDoc(doc(db('banu'), `${ab}/b1`), dm('banu', 'ali')));
    await seed(async (f) => {
      await deleteDoc(doc(f, 'users/ali/friends/banu'));
      await deleteDoc(doc(f, 'users/banu/friends/ali'));
    });
    await assertFails(getDocs(collection(db('ali'), ab)));
    await assertFails(setDoc(doc(db('ali'), `${ab}/a2`), dm('ali', 'banu')));
    const mine = await assertSucceeds(getDocs(query(collection(db('ali'), ab), where('from', '==', 'ali'))));
    assert.deepEqual(mine.docs.map((d) => d.id), ['a1']);
    await assertFails(getDoc(doc(db('ali'), `${ab}/b1`)));
    await assertSucceeds(deleteDoc(doc(db('ali'), `${ab}/a1`)));
  });

  test('sohbet dizini: gönderen iki tarafınkini de günceller, yalnız sahibi okur', async () => {
    await makeFriends('ali', 'banu');
    // Mesaj ve iki dizin tek toplu yazımda.
    const fb = db('banu');
    const b = writeBatch(fb);
    b.set(doc(fb, `${ab}/b1`), dm('banu', 'ali'));
    b.set(doc(fb, 'users/ali/threads/banu'), thread('banu'));
    b.set(doc(fb, 'users/banu/threads/ali'), thread('banu'));
    await assertSucceeds(b.commit());
    await assertSucceeds(getDocs(collection(db('ali'), 'users/ali/threads')));
    await assertFails(getDoc(doc(db('banu'), 'users/ali/threads/banu')));
    await assertFails(getDocs(collection(anon(), 'users/ali/threads')));
    await assertSucceeds(setDoc(doc(db('ali'), 'users/ali/threads/banu'), thread('ali')));
    // Yalnız iki taraf, yalnız arkadaşken, kendi adına, sunucu saatiyle.
    await assertFails(setDoc(doc(db('cem'), 'users/ali/threads/banu'), thread('cem')));
    await assertFails(setDoc(doc(db('cem'), 'users/ali/threads/cem'), thread('cem')));
    await assertFails(setDoc(doc(db('ali'), 'users/ali/threads/ali'), thread('ali')));
    await assertFails(setDoc(doc(db('ali'), 'users/ali/threads/banu'), thread('ali', { text: 'x' })));
    await assertFails(setDoc(doc(db('ali'), 'users/ali/threads/banu'), thread('ali', { at: Timestamp.now() })));
    await assertFails(setDoc(doc(db('ali'), 'users/ali/threads/banu'), thread('banu')));
    await assertFails(setDoc(doc(db('ali'), 'users/ali/threads/banu'), thread('ali', { expireAt: 'x' })));
    await assertFails(setDoc(doc(anon(), 'users/ali/threads/banu'), thread('ali')));
    // Silme: iki taraf da (hesabı silen, karşı taraftaki dizini de temizler).
    await assertFails(deleteDoc(doc(db('cem'), 'users/ali/threads/banu')));
    await assertFails(deleteDoc(doc(anon(), 'users/ali/threads/banu')));
    await assertSucceeds(deleteDoc(doc(db('banu'), 'users/ali/threads/banu')));
    await assertSucceeds(deleteDoc(doc(db('banu'), 'users/banu/threads/ali')));
  });
});
