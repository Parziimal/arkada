// Gizlilik politikası ve hesap silme sayfalarını Firebase Hosting için üretir.
// Kaynak: uygulamanın kendi metinleri (assets/legal/*.md) → uygulama ve web
// sitesi hep aynı metni gösterir (DECISIONS D42).
//
// Çalıştır:  node firebase/scripts/build-site.mjs   (deploy'da kendiliğinden çalışır)
// İletişim adresi: PRIVACY_CONTACT ortam değişkeni ya da kökteki .env dosyası.
import { cpSync, existsSync, mkdirSync, readFileSync, rmSync, writeFileSync } from 'node:fs';
import { dirname, join } from 'node:path';
import { fileURLToPath } from 'node:url';

const root = join(dirname(fileURLToPath(import.meta.url)), '..', '..');
const out = join(root, 'firebase', 'public');

function contactFromEnv() {
  if (process.env.PRIVACY_CONTACT) return process.env.PRIVACY_CONTACT.trim();
  const env = join(root, '.env');
  if (!existsSync(env)) return '';
  const m = readFileSync(env, 'utf8').match(/^PRIVACY_CONTACT=(.*)$/m);
  return m ? m[1].trim() : '';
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
<nav><a href="/">Arkada</a><a href="/gizlilik">Gizlilik</a><a href="/privacy">Privacy</a><a href="/hesap-silme">Hesap silme / Delete account</a></nav>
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
  writeFileSync(join(out, 'index.html'), page({
    lang: 'tr',
    title: 'Arkada',
    body: markdownToHtml(`# Arkada 🗺️💕

Arkadaşlarınla canlı konum paylaşımı ve buluşma.

- [gizlilik]
- [privacy]
- [hesap-silme]`, raw)
      .replace('[gizlilik]', '<a href="/gizlilik">Gizlilik politikası</a>')
      .replace('[privacy]', '<a href="/privacy">Privacy policy</a>')
      .replace('[hesap-silme]', '<a href="/hesap-silme">Hesabını sil / Delete your account</a>'),
  }));
  return { out, contactSet: Boolean(raw) };
}

if (process.argv[1] === fileURLToPath(import.meta.url)) {
  const r = build();
  console.log(`Site üretildi: ${r.out}${r.contactSet ? '' : ' (PRIVACY_CONTACT boş: yer tutucu metin kullanıldı)'}`);
}
