// Bir kullanıcının hesabını kapatır ve/veya bütün verisini siler (D76).
// Ne zaman kullanılır: docs/OLAY_MUDAHALE.md (kötüye kullanım, KVKK silme talebi).
//
//   cd firebase
//   node scripts/delete-user.mjs --email kisi@ornek.com              # yalnız plan (hiçbir şey değişmez)
//   node scripts/delete-user.mjs --uid <uid> --disable-only --yes    # hesabı kapat, oturumları iptal et
//   node scripts/delete-user.mjs --phone +905551112233 --yes         # kapat, veriyi sil, hesabı sil
//
// Varsayılan hedef yerel emulator'dür. Gerçek proje için --project <proje-id> ver.
// Yetki: `gcloud auth application-default login` ya da GOOGLE_APPLICATION_CREDENTIALS
// (yönetici hesabı JSON'u; repoya ASLA koyma, .gitignore ve gizli bilgi taraması engeller).
//
// Seçenekler:
//   --uid | --email | --phone   kişiyi bul (biri zorunlu)
//   --project <id>              gerçek Firebase projesi (yoksa emulator: demo-arkada)
//   --yes                       uygula (yoksa yalnız ne yapılacağını yazar)
//   --disable-only              yalnız hesabı kapat + oturumlarını iptal et; veri kalır
//   --keep-auth                 veriyi sil ama Auth hesabını silme (kapalı kalır)

import { initializeApp, applicationDefault } from 'firebase-admin/app';
import { getAuth } from 'firebase-admin/auth';
import { getFirestore } from 'firebase-admin/firestore';

import { deleteUserData, describePlan, planUserDeletion } from './user-data.mjs';

const args = process.argv.slice(2);
const flag = (k) => args.includes(`--${k}`);
const opt = (k) => {
  const i = args.indexOf(`--${k}`);
  return i >= 0 ? args[i + 1] : undefined;
};

function fail(msg) {
  console.error(`HATA: ${msg}`);
  process.exit(1);
}

const project = opt('project');
let app;
if (project) {
  if (process.env.FIRESTORE_EMULATOR_HOST || process.env.FIREBASE_AUTH_EMULATOR_HOST) {
    fail('--project verildi ama emulator değişkenleri ayarlı; karışmasın diye durdum. Önce unset et.');
  }
  app = initializeApp({ projectId: project, credential: applicationDefault() });
} else {
  process.env.FIRESTORE_EMULATOR_HOST ??= '127.0.0.1:8080';
  process.env.FIREBASE_AUTH_EMULATOR_HOST ??= '127.0.0.1:9099';
  app = initializeApp({ projectId: process.env.GCLOUD_PROJECT ?? 'demo-arkada' });
}
const db = getFirestore(app);
const auth = getAuth(app);
const target = project ? `GERÇEK PROJE ${project}` : 'emulator';

async function resolveUid() {
  if (opt('uid')) return opt('uid');
  try {
    if (opt('email')) return (await auth.getUserByEmail(opt('email'))).uid;
    if (opt('phone')) return (await auth.getUserByPhoneNumber(opt('phone'))).uid;
  } catch (e) {
    fail(`Auth'ta bulunamadı (${e.code ?? e.message}). Hesap silinmişse kalan veri için --uid ver.`);
  }
  fail('--uid, --email ya da --phone gerekli.');
}

const uid = await resolveUid();
const authUser = await auth.getUser(uid).catch(() => null);
console.log(`Hedef: ${target}`);
console.log(`Auth hesabı: ${authUser ? `${authUser.disabled ? 'kapalı' : 'açık'}` : 'yok'}`);

if (flag('disable-only')) {
  if (!authUser) fail('Auth hesabı yok; kapatılacak bir şey yok.');
  if (!flag('yes')) {
    console.log('Plan: hesabı kapat, oturumlarını iptal et. Uygulamak için --yes.');
    process.exit(0);
  }
  await auth.updateUser(uid, { disabled: true });
  await auth.revokeRefreshTokens(uid);
  console.log('Hesap kapatıldı, oturumlar iptal edildi. Açık oturumun kimlik jetonu en çok 1 saat daha geçerli.');
  process.exit(0);
}

const plan = await planUserDeletion(db, uid);
console.log(describePlan(plan));
console.log('Saklananlar: başkalarının bu kişi hakkındaki şikâyetleri ve engel kayıtları.');
if (!flag('yes')) {
  console.log(`\nHiçbir şey değişmedi. Uygulamak için aynı komuta --yes ekle${authUser && !flag('keep-auth') ? ' (Auth hesabı da silinir)' : ''}.`);
  process.exit(0);
}

// Önce kapat: silme sürerken kişi yeniden yazamasın.
if (authUser && !authUser.disabled) {
  await auth.updateUser(uid, { disabled: true });
  await auth.revokeRefreshTokens(uid);
  console.log('Hesap kapatıldı.');
}
await deleteUserData(db, uid);
console.log('Firestore verisi silindi.');
if (authUser && !flag('keep-auth')) {
  await auth.deleteUser(uid);
  console.log('Auth hesabı silindi.');
}
const after = await planUserDeletion(db, uid);
const left = Object.values(after.counts).reduce((a, b) => a + b, 0) + (after.hasProfile ? 1 : 0) + (after.hasLocation ? 1 : 0) + (after.hasStatus ? 1 : 0);
console.log(left === 0 ? 'Doğrulandı: kişiye ait belge kalmadı.' : `UYARI: ${left} kayıt kaldı:\n${describePlan(after)}`);
process.exit(left === 0 ? 0 : 2);
