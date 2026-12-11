// Gizlilik politikası, kullanım koşulları ve hesap silme sayfalarını Firebase
// Hosting için üretir.
// Kaynak: uygulamanın kendi metinleri (assets/legal/*.md) → uygulama ve web
// sitesi hep aynı metni gösterir (DECISIONS D42).
//
// Çalıştır:  node firebase/scripts/build-site.mjs   (deploy'da kendiliğinden çalışır)
// İletişim adresi: PRIVACY_CONTACT ortam değişkeni ya da kökteki .env dosyası.
//
// Şifresiz giriş (D47): ANDROID_CERT_SHA256 verilirse
// /.well-known/assetlinks.json üretilir. Android, e-postadaki giriş
// bağlantısını tarayıcı yerine doğrudan uygulamada açar (App Links).
// /giris sayfası, bağlantı yine de tarayıcıda açılırsa ne yapılacağını anlatır.
import { cpSync, existsSync, mkdirSync, readFileSync, rmSync, writeFileSync } from 'node:fs';
import { dirname, join } from 'node:path';
import { fileURLToPath } from 'node:url';

const root = join(dirname(fileURLToPath(import.meta.url)), '..', '..');
const out = join(root, 'firebase', 'public');

/** Ortam değişkeni, yoksa kökteki .env dosyasındaki değer. */
function setting(name) {
  if (process.env[name]) return process.env[name].trim();
  const env = join(root, '.env');
  if (!existsSync(env)) return '';
  const m = readFileSync(env, 'utf8').match(new RegExp(`^${name}=(.*)$`, 'm'));
  return m ? m[1].trim() : '';
}

const contactFromEnv = () => setting('PRIVACY_CONTACT');

/** "ab cd…" / "AB:CD:…" → "AB:CD:…" (32 bayt). Geçersizse null. */
export function normalizeFingerprint(s) {
  const hex = s.replace(/[^0-9a-fA-F]/g, '').toUpperCase();
  if (hex.length !== 64) return null;
  return hex.match(/../g).join(':');
}

/** Android App Links doğrulama dosyası (yoksa null). */
export function assetLinks(certs = setting('ANDROID_CERT_SHA256'),
  pkg = setting('ANDROID_PACKAGE') || 'com.arkadatakip.app') {
  const prints = certs.split(',').map((x) => x.trim()).filter(Boolean).map(normalizeFingerprint);
  if (!prints.length) return null;
  if (prints.includes(null)) throw new Error('ANDROID_CERT_SHA256: 64 onaltılık rakamlık SHA-256 olmalı (virgülle birden çok)');
  return [{
    relation: ['delegate_permission/common.handle_all_urls'],
    target: { namespace: 'android_app', package_name: pkg, sha256_cert_fingerprints: prints },
  }];
}

const esc = (s) => s.replace(/&/g, '&amp;').replace(/</g, '&lt;').replace(/>/g, '&gt;');

function inline(s, contact) {
  let h = esc(s)
    .replace(/\*\*(.+?)\*\*/g, '<strong>$1</strong>')
    .replace(/\*(.+?)\*/g, '<em>$1</em>');
  if (contact.includes('@') && !contact.includes(' ')) {
    h = h.replaceAll(esc(contact), `<a href="mailto:${esc(contact)}">${esc(contact)}</a>`);
  }
  return h;
}

/** Uygulamadaki MarkdownLite ile aynı alt küme: #, ##, -, ---, paragraf. */
export function markdownToHtml(md, contact) {
  const html = [];
  let para = [];
  let list = false;
  const flush = () => {
    if (para.length) html.push(`<p>${inline(para.join(' '), contact)}</p>`);
    para = [];
    if (list) html.push('</ul>');
    list = false;
  };
  for (const raw of md.split('\n')) {
    const line = raw.trimEnd();
    if (line.startsWith('# ')) { flush(); html.push(`<h1>${inline(line.slice(2), contact)}</h1>`); }
    else if (line.startsWith('## ')) { flush(); html.push(`<h2>${inline(line.slice(3), contact)}</h2>`); }
    else if (line === '---') { flush(); html.push('<hr>'); }
    else if (line.startsWith('- ')) {
      if (para.length) { html.push(`<p>${inline(para.join(' '), contact)}</p>`); para = []; }
      if (!list) { html.push('<ul>'); list = true; }
      html.push(`<li>${inline(line.slice(2), contact)}</li>`);
    } else if (line === '') flush();
    else { if (list) { html.push('</ul>'); list = false; } para.push(line); }
  }
  flush();
  return html.join('\n');
}

function page({ lang, title, body }) {
  return `<!DOCTYPE html>
<html lang="${lang}">
<head>
<meta charset="utf-8">
<meta name="viewport" content="width=device-width, initial-scale=1">
<title>${esc(title)}</title>
<link rel="stylesheet" href="/style.css">
</head>
<body>
<main>
<nav><a href="/">Arkada</a><a href="/gizlilik">Gizlilik</a><a href="/privacy">Privacy</a><a href="/kosullar">Koşullar</a><a href="/terms">Terms</a><a href="/hesap-silme">Hesap silme / Delete account</a></nav>
<article>
${body}
</article>
<footer>Arkada</footer>
</main>
</body>
</html>
`;
}

export function build() {
  const raw = contactFromEnv();
  const contact = {
    tr: raw || 'uygulamanın mağaza sayfasındaki geliştirici iletişim adresi',
    en: raw || "the developer contact address on the app's store page",
  };
  rmSync(out, { recursive: true, force: true });
  mkdirSync(out, { recursive: true });
  cpSync(join(root, 'firebase', 'site', 'style.css'), join(out, 'style.css'));

  const pages = [
    { file: 'gizlilik.html', lang: 'tr', title: 'Arkada: Gizlilik Politikası',
      md: readFileSync(join(root, 'assets', 'legal', 'privacy_tr.md'), 'utf8'), c: contact.tr },
    { file: 'privacy.html', lang: 'en', title: 'Arkada: Privacy Policy',
      md: readFileSync(join(root, 'assets', 'legal', 'privacy_en.md'), 'utf8'), c: contact.en },
    { file: 'kosullar.html', lang: 'tr', title: 'Arkada: Kullanım Koşulları',
      md: readFileSync(join(root, 'assets', 'legal', 'terms_tr.md'), 'utf8'), c: contact.tr },
    { file: 'terms.html', lang: 'en', title: 'Arkada: Terms of Use',
      md: readFileSync(join(root, 'assets', 'legal', 'terms_en.md'), 'utf8'), c: contact.en },
    { file: 'hesap-silme.html', lang: 'tr', title: 'Arkada: Hesap silme / Delete account',
      md: readFileSync(join(root, 'firebase', 'site', 'hesap-silme.md'), 'utf8'), c: contact.tr },
  ];
  for (const p of pages) {
    // Hesap silme sayfası iki dilli: İngilizce bölümde İngilizce yer tutucu.
    let md = p.md;
    if (p.file === 'hesap-silme.html') {
      const [tr, en = ''] = md.split('\n---\n');
      md = `${tr.replaceAll('{{contact}}', contact.tr)}\n---\n${en.replaceAll('{{contact}}', contact.en)}`;
    } else {
      md = md.replaceAll('{{contact}}', p.c);
    }
    writeFileSync(join(out, p.file), page({ lang: p.lang, title: p.title, body: markdownToHtml(md, raw) }));
  }
  // Giriş bağlantısı tarayıcıda açılırsa (uygulama yoksa ya da App Links
  // doğrulanmamışsa) gösterilen sayfa.
  writeFileSync(join(out, 'giris.html'), page({
    lang: 'tr',
    title: 'Arkada: Giriş',
    body: markdownToHtml(`# Giriş bağlantısı 📬

Bu bağlantı **Arkada uygulamasında** açılmalı.

- Telefonunda e-postayı aç ve bağlantıya uzun bas → **Bağlantıyı kopyala**.
- Arkada'yı aç → giriş ekranındaki **Kopyaladığım bağlantıyı kullan** düğmesine dokun.

---

# Sign-in link 📬

This link should open in the **Arkada app**.

- On your phone, long-press the link in the email → **Copy link**.
- Open Arkada → tap **Use the link I copied** on the sign-in screen.`, raw),
  }));
  // Davet bağlantısı (D63) tarayıcıda açılırsa: /i/<kod> → davet.html
  // (firebase.json rewrite). Kod sayfadaki küçük betikle "Arkada'da aç"
  // bağlantısına (arkada://i/<kod>) konur; satır içi betik yok (CSP).
  cpSync(join(root, 'firebase', 'site', 'davet.js'), join(out, 'davet.js'));
  const store = `https://play.google.com/store/apps/details?id=${setting('ANDROID_PACKAGE') || 'com.arkadatakip.app'}`;
  writeFileSync(join(out, 'davet.html'), page({
    lang: 'tr',
    title: 'Arkada: Arkadaşlık daveti',
    body: markdownToHtml(`# Arkadaşlık daveti 👋

Bir arkadaşın seni **Arkada**'da arkadaş olarak eklemek istiyor.

- [ac-tr]
- Uygulama yüklü değilse: [indir-tr], sonra bu bağlantıyı yeniden aç.

Bağlantıyı açınca arkadaşına bir istek gider; o kabul edince birbirinizi haritada görürsünüz. Bağlantı 48 saat geçerlidir.

---

# Friend invite 👋

A friend wants to add you on **Arkada**.

- [ac-en]
- If the app is not installed: [indir-en], then open this link again.

Opening the link sends your friend a request; once they accept, you see each other on the map. The link is valid for 48 hours.`, raw)
      .replace('[ac-tr]', '<a data-invite href="/">Arkada\'da aç</a>')
      .replace('[ac-en]', '<a data-invite href="/">Open in Arkada</a>')
      .replace('[indir-tr]', `<a href="${store}">Google Play'den indir</a>`)
      .replace('[indir-en]', `<a href="${store}">get it on Google Play</a>`),
  }).replace('</body>', '<script src="/davet.js"></script>\n</body>'));

  const links = assetLinks();
  if (links) {
    mkdirSync(join(out, '.well-known'), { recursive: true });
    writeFileSync(join(out, '.well-known', 'assetlinks.json'), `${JSON.stringify(links, null, 2)}\n`);
  }

  writeFileSync(join(out, 'index.html'), page({
    lang: 'tr',
    title: 'Arkada',
    body: markdownToHtml(`# Arkada 🗺️💕

Arkadaşlarınla canlı konum paylaşımı ve buluşma.

- [gizlilik]
- [privacy]
- [kosullar]
- [terms]
- [hesap-silme]`, raw)
      .replace('[gizlilik]', '<a href="/gizlilik">Gizlilik politikası</a>')
      .replace('[privacy]', '<a href="/privacy">Privacy policy</a>')
      .replace('[kosullar]', '<a href="/kosullar">Kullanım koşulları</a>')
      .replace('[terms]', '<a href="/terms">Terms of use</a>')
      .replace('[hesap-silme]', '<a href="/hesap-silme">Hesabını sil / Delete your account</a>'),
  }));
  return { out, contactSet: Boolean(raw), assetLinks: Boolean(links) };
}

if (process.argv[1] === fileURLToPath(import.meta.url)) {
  const r = build();
  console.log(`Site üretildi: ${r.out}${r.contactSet ? '' : ' (PRIVACY_CONTACT boş: yer tutucu metin kullanıldı)'}`);
  if (!r.assetLinks) {
    console.log('ANDROID_CERT_SHA256 boş: assetlinks.json üretilmedi; e-postadaki giriş bağlantısı tarayıcıda açılır (kopyala-yapıştır gerekir).');
  }
}
