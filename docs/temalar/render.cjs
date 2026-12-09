// Harita teması ve "Görünüm" ayarları önizlemelerini üretir (GELISTIRME_PLANI.md §4).
// Bunlar KAVRAM görselleri: gerçek harita karosu değil, temanın renklerini aynı
// yapay mahalle üzerinde gösterir. Gerçek önizlemeler tema altyapısıyla birlikte
// MapLibre'den üretilecek (§4.5).
//
// Kullanım:  node docs/temalar/render.cjs   (Playwright + Chromium gerekir)
const fs = require('node:fs');
const path = require('node:path');
const { chromium } = require('playwright');

const dir = __dirname;
const { temalar } = JSON.parse(fs.readFileSync(path.join(dir, 'temalar.json'), 'utf8'));

// WCAG göreli parlaklık ve kontrast oranı
function lum(hex) {
  const v = [1, 3, 5].map((i) => parseInt(hex.slice(i, i + 2), 16) / 255)
    .map((c) => (c <= 0.03928 ? c / 12.92 : ((c + 0.055) / 1.055) ** 2.4));
  return 0.2126 * v[0] + 0.7152 * v[1] + 0.0722 * v[2];
}
function contrast(a, b) {
  const [x, y] = [lum(a), lum(b)].sort((p, q) => q - p);
  return (x + 0.05) / (y + 0.05);
}
const fmt = (n) => n.toFixed(1).replace('.', ',');

/** Aynı yapay mahallenin temayla boyanmış SVG'si (300×300 koordinat). */
function mapSvg(t, size = 300, { labels = true } = {}) {
  const txt = (x, y, s, fill, extra = '') =>
    `<text x="${x}" y="${y}" fill="${fill}" stroke="${t.halo}" stroke-width="3" paint-order="stroke" ` +
    `stroke-linejoin="round" ${extra}>${s}</text>`;
  const blocks = [
    [18, 18, 56, 36], [18, 82, 56, 18], [106, 18, 78, 36], [106, 82, 30, 50], [146, 82, 38, 22],
    [216, 120, 66, 26], [18, 160, 56, 14], [106, 160, 78, 18], [216, 160, 40, 18],
  ];
  const buildings = blocks.map(([x, y, w, h], i) => {
    const tall = i % 3 === 0;
    return (tall ? `<rect x="${x + 4}" y="${y + 4}" width="${w}" height="${h}" rx="3" fill="${t.buildingHigh}"/>` : '') +
      `<rect x="${x}" y="${y}" width="${w}" height="${h}" rx="3" fill="${t.building}"/>`;
  }).join('');
  const road = (d, w, color, casing) =>
    `<path d="${d}" fill="none" stroke="${casing}" stroke-width="${w + 3}" stroke-linecap="round"/>` +
    `<path d="${d}" fill="none" stroke="${color}" stroke-width="${w}" stroke-linecap="round"/>`;
  const glow = t.id === 'neon'
    ? `<path d="M-10,118 C80,108 180,132 310,124" fill="none" stroke="${t.roadPrimary}" stroke-width="16" opacity="0.25" filter="url(#blur-${t.id})"/>`
    : '';
  const avatar = (x, y, fill, initial) =>
    `<circle cx="${x}" cy="${y}" r="15" fill="${fill}" stroke="#FFFFFF" stroke-width="3"/>` +
    `<text x="${x}" y="${y + 5}" text-anchor="middle" font-size="14" font-weight="700" fill="#4A3F55">${initial}</text>`;
  return `<svg xmlns="http://www.w3.org/2000/svg" viewBox="0 0 300 300" width="${size}" height="${size}" role="img" aria-label="${t.ad} harita teması">
  <defs><filter id="blur-${t.id}"><feGaussianBlur stdDeviation="4"/></filter></defs>
  <rect width="300" height="300" fill="${t.bg}"/>
  <rect x="8" y="8" width="186" height="178" rx="6" fill="${t.residential}"/>
  <rect x="196" y="28" width="92" height="74" rx="20" fill="${t.park}"/>
  <path d="M0,214 C70,196 110,244 170,252 C220,258 250,290 300,284 L300,300 L0,300 Z" fill="${t.water}"/>
  ${buildings}
  ${road('M90,0 L90,200', 5, t.roadMinor, t.casing)}
  ${road('M200,0 L200,196', 5, t.roadMinor, t.casing)}
  ${road('M0,70 L300,70', 5, t.roadMinor, t.casing)}
  ${road('M0,150 L300,150', 5, t.roadMinor, t.casing)}
  ${glow}
  ${road('M-10,118 C80,108 180,132 310,124', 9, t.roadPrimary, t.id === 'kontrast' ? '#000000' : t.casing)}
  ${road('M-10,196 C80,180 170,214 310,232', 11, t.roadMotorway, t.id === 'kontrast' ? '#000000' : t.casing)}
  ${labels ? `
  ${txt(16, 112, 'Bağdat Cd.', t.label, 'font-size="11" font-weight="600"')}
  ${txt(120, 62, 'MODA', t.label, 'font-size="12" font-weight="800" letter-spacing="2"')}
  ${txt(204, 52, 'Park', t.label, 'font-size="10"')}
  ${`<text x="196" y="276" fill="${t.waterLabel}" font-size="12" font-style="italic">Marmara</text>`}` : ''}
  <circle cx="150" cy="134" r="26" fill="#FF8FAB" opacity="0.14"/>
  ${avatar(60, 132, '#F9C6D3', 'A')}
  ${avatar(236, 186, '#A8DADC', 'M')}
  <circle cx="150" cy="134" r="12" fill="#FF8FAB" stroke="#FFFFFF" stroke-width="3"/>
  <path d="M255,40 c-10,0 -18,8 -18,18 c0,13 18,30 18,30 c0,0 18,-17 18,-30 c0,-10 -8,-18 -18,-18 z"
        fill="${t.pin}" stroke="${t.pinOutline}" stroke-width="2.5"/>
  <circle cx="255" cy="58" r="5.5" fill="#FFFFFF"/>
</svg>`;
}

function themesPage() {
  const cards = temalar.map((t, i) => {
    const c1 = contrast(t.label, t.bg);
    const c2 = contrast(t.waterLabel, t.water);
    const c3 = contrast(t.pin, t.bg);
    const c4 = contrast(t.pinOutline, t.bg);
    return `<figure class="card">
      ${mapSvg(t)}
      <figcaption>
        <div class="name"><span class="num">${i + 1}</span>${t.ad} <span class="en">· ${t.name}</span></div>
        <div class="char">${t.karakter}</div>
        <div class="chips">
          <span>Etiket ${fmt(c1)}:1</span><span>Su ${fmt(c2)}:1</span><span>İğne ${fmt(c3)}:1${c3 < 3 ? ` · çerçeve ${fmt(c4)}:1` : ''}</span>
        </div>
        <div class="sw">${['bg', 'water', 'park', 'building', 'roadPrimary', 'roadMotorway', 'label', 'pin']
          .map((k) => `<i style="background:${t[k]}" title="${k} ${t[k]}"></i>`).join('')}</div>
      </figcaption>
    </figure>`;
  }).join('');
  return `<!doctype html><html lang="tr"><head><meta charset="utf-8"><style>
  body{margin:0;background:#F4F1EC;font-family:Inter,'DejaVu Sans',sans-serif;color:#2B2433}
  .wrap{padding:40px 40px 48px;width:1676px;box-sizing:border-box}
  h1{margin:0 0 6px;font-size:34px;letter-spacing:-0.5px}
  p.lead{margin:0 0 28px;font-size:16px;color:#5A5163;max-width:1100px;line-height:1.45}
  .grid{display:grid;grid-template-columns:repeat(5,300px);gap:28px 24px}
  .card{margin:0;background:#FFFFFF;border-radius:22px;overflow:hidden;box-shadow:0 2px 10px rgba(40,30,50,.08)}
  .card svg{display:block}
  figcaption{padding:12px 14px 14px}
  .name{font-weight:700;font-size:17px;display:flex;align-items:center;gap:8px}
  .num{display:inline-grid;place-items:center;width:22px;height:22px;border-radius:50%;background:#2B2433;color:#fff;font-size:12px}
  .en{font-weight:500;color:#7A7183;font-size:14px}
  .char{font-size:13px;color:#5A5163;margin:4px 0 8px;line-height:1.35}
  .chips{display:flex;gap:6px;flex-wrap:wrap}
  .chips span{font-size:11.5px;background:#F1EDF4;border-radius:999px;padding:3px 8px;color:#3D3447}
  .sw{display:flex;gap:4px;margin-top:10px}
  .sw i{flex:1;height:14px;border-radius:4px;box-shadow:inset 0 0 0 1px rgba(0,0,0,.08)}
  .foot{margin-top:22px;font-size:13px;color:#6B6274}
  </style></head><body><div class="wrap">
  <h1>Arkada · Harita teması önerileri</h1>
  <p class="lead">Aynı yapay mahalle her temanın renkleriyle boyandı: konut alanı, park, deniz, ara sokaklar,
  ana cadde, sahil yolu, 3B binalar (gölgeli olanlar), iki arkadaş, sen (pembe nokta) ve buluşma iğnesi.
  Altındaki oranlar WCAG kontrastı: etiket/zemin, su etiketi/su ve iğne/zemin (3:1'in altındaysa
  iğnenin koyu çerçevesi de). Hedef: yazılar ≥ 4,5:1, iğne ≥ 3:1. Kaynak: <b>docs/temalar/temalar.json</b> · Plan: GELISTIRME_PLANI.md §4.5</p>
  <div class="grid">${cards}</div>
  <div class="foot">Kavram görseli: gerçek önizlemeler tema altyapısı kurulunca MapLibre ile aynı semtten üretilecek.</div>
  </div></body></html>`;
}

/** "Görünüm" ayarları alt penceresi: açık ve koyu telefon kavramı. */
function appearancePage() {
  const light = {
    frame: '#FFFFFF', sheet: '#FFFFFF', text: '#4A3F55', sub: '#6B5E70', track: '#F3EEF5', chip: '#FFF1F4',
    seg: 'Açık', map: temalar.find((t) => t.id === 'pastel'), border: '#EDE6F0', title: 'Açık tema',
  };
  const dark = {
    frame: '#17141F', sheet: '#221D2E', text: '#EDE7F6', sub: '#B9AFC8', track: '#2A2438', chip: '#3A2431',
    seg: 'Koyu', map: temalar.find((t) => t.id === 'gece'), border: '#342D44', title: 'Koyu tema',
  };
  const accents = ['#FF8FAB', '#B79CED', '#5FD3A0', '#FFA987', '#6EC1FF', '#F7D35C'];
  const picks = ['pastel', 'gece', 'kagit', 'okyanus'].map((id) => temalar.find((t) => t.id === id));

  const phone = (m) => `<div class="col"><div class="cap">${m.title}</div>
  <div class="phone" style="background:${m.frame}">
    <div class="mapbg">${mapSvg(m.map, 390, { labels: true })}</div>
    <div class="sheet" style="background:${m.sheet};color:${m.text}">
      <div class="handle" style="background:${m.border}"></div>
      <h2>Görünüm</h2>
      <div class="lbl" style="color:${m.sub}">Uygulama teması</div>
      <div class="seg" style="background:${m.track}">
        ${['Sistem', 'Açık', 'Koyu'].map((s) => `<button style="${s === m.seg
          ? `background:#FF8FAB;color:#2B1B24` : `background:transparent;color:${m.text}`}">${s}</button>`).join('')}
      </div>
      <div class="lbl" style="color:${m.sub}">Vurgu rengi</div>
      <div class="dots">${accents.map((c, i) => `<span class="dot" style="background:${c};${i === 0
        ? `box-shadow:0 0 0 3px ${m.sheet},0 0 0 5px ${c}` : ''}"></span>`).join('')}
        <span class="you" style="border-color:${m.border};color:${m.sub}">Sistem</span></div>
      <div class="lbl" style="color:${m.sub}">Harita teması</div>
      <div class="carousel">${picks.map((t) => `<div class="mini" style="border-color:${t.id === m.map.id ? '#FF8FAB' : m.border}">
          ${mapSvg(t, 104, { labels: false })}<div class="mname">${t.ad}</div></div>`).join('')}</div>
      ${[['Gece otomatik geçiş', 'Gün batımında Gece teması', true], ['Mevsimsel tema', 'Kışın karlı harita', false]]
        .map(([a, b, on]) => `<div class="row"><div><div class="rt">${a}</div><div class="rs" style="color:${m.sub}">${b}</div></div>
        <span class="sw" style="background:${on ? '#FF8FAB' : m.track};${on ? '' : `box-shadow:inset 0 0 0 2px ${m.sub}`}"><span class="knob" style="${on ? 'left:22px' : 'left:3px'}"></span></span></div>`).join('')}
    </div>
  </div></div>`;
  return `<!doctype html><html lang="tr"><head><meta charset="utf-8"><style>
  body{margin:0;background:#ECE7F0;font-family:Inter,'DejaVu Sans',sans-serif;color:#2B2433}
  .wrap{padding:36px 40px 40px;width:980px;box-sizing:border-box}
  h1{margin:0 0 6px;font-size:30px}
  p{margin:0 0 24px;color:#5A5163;font-size:15px;line-height:1.45}
  .cols{display:flex;gap:56px;justify-content:center}
  .cap{font-weight:700;margin:0 0 10px 6px}
  .phone{width:390px;height:844px;border-radius:44px;overflow:hidden;position:relative;box-shadow:0 18px 40px rgba(40,25,60,.22),0 0 0 10px #2B2433}
  .mapbg{position:absolute;top:0;left:0;width:390px;height:390px}
  .sheet{position:absolute;left:0;right:0;bottom:0;height:540px;border-radius:28px 28px 0 0;padding:10px 22px 0;box-sizing:border-box;box-shadow:0 -6px 24px rgba(0,0,0,.12)}
  .handle{width:40px;height:5px;border-radius:3px;margin:0 auto 10px}
  h2{margin:0 0 10px;font-size:22px}
  .lbl{font-size:13px;font-weight:600;margin:14px 0 8px}
  .seg{display:flex;border-radius:999px;padding:4px;gap:4px}
  .seg button{flex:1;border:0;border-radius:999px;height:40px;font:600 15px Inter,sans-serif}
  .dots{display:flex;align-items:center;gap:14px}
  .dot{width:30px;height:30px;border-radius:50%;display:inline-block}
  .you{border:1.5px solid;border-radius:999px;padding:5px 10px;font-size:12px}
  .carousel{display:flex;gap:10px;overflow:hidden;margin-right:-22px}
  .mini{flex:0 0 auto;width:104px;border:3px solid;border-radius:18px;overflow:hidden}
  .mini svg{display:block}
  .mname{font-size:12px;font-weight:600;text-align:center;padding:5px 0 6px}
  .row{display:flex;justify-content:space-between;align-items:center;margin-top:14px}
  .rt{font-weight:600;font-size:15px}.rs{font-size:12.5px;margin-top:2px}
  .sw{width:48px;height:29px;border-radius:999px;position:relative;flex:0 0 auto}
  .knob{position:absolute;top:3px;width:23px;height:23px;border-radius:50%;background:#FFFFFF;box-shadow:0 1px 3px rgba(0,0,0,.25)}
  </style></head><body><div class="wrap">
  <h1>Arkada · "Görünüm" ayarları (kavram)</h1>
  <p>Ayarlar → Görünüm alt penceresi. Arkada harita, seçilen temayla canlı değişir. Uygulama teması
  (Sistem/Açık/Koyu), vurgu rengi (6 renk + Android 12+ sistem renkleri), harita teması kartları,
  gece otomatik geçiş ve mevsimsel tema. Plan: GELISTIRME_PLANI.md §4.2–4.5.</p>
  <div class="cols">${phone(light)}${phone(dark)}</div>
  </div></body></html>`;
}

(async () => {
  const browser = await chromium.launch();
  const page = await browser.newPage({ deviceScaleFactor: 2, viewport: { width: 1676, height: 900 } });
  for (const [name, html, width] of [
    ['harita-temalari.png', themesPage(), 1676],
    ['gorunum-ayarlari.png', appearancePage(), 980],
  ]) {
    await page.setViewportSize({ width, height: 900 });
    await page.setContent(html, { waitUntil: 'load' });
    await page.screenshot({ path: path.join(dir, name), fullPage: true });
    console.log('✔', name);
  }
  await browser.close();
})();
