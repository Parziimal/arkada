// Bir harita stilini maplibre-gl-js ile başsız Chromium'da çizip PNG yazar.
// Emülatör gerekmez; karolar ve yazı tipleri OpenFreeMap'ten gelir.
//
//   npm --prefix tool/map_preview ci
//   node tool/map_preview/render.mjs build/map_preview/night.json night.png \
//     [boylam enlem zoom eğim 3b]
//
// Varsayılan: Kadıköy, zoom 15, düz, 2B binalar. "3b" 1 ise yürüyüş
// modundaki gibi 3B binalar açılır. Playwright ve Chromium kurulu olmalı
// (`npx playwright install chromium`).
import { createRequire } from 'node:module';
import fs from 'node:fs';
import path from 'node:path';
import { fileURLToPath } from 'node:url';

const require = createRequire(import.meta.url);
const { chromium } = require('playwright');
const here = path.dirname(fileURLToPath(import.meta.url));

const [styleFile, out, lng = '29.0287', lat = '40.9876', zoom = '15', pitch = '0', show3d = '0'] =
  process.argv.slice(2);
if (!styleFile || !out) {
  console.error('kullanım: render.mjs <stil.json> <çıktı.png> [boylam enlem zoom eğim 3b]');
  process.exit(2);
}
const style = JSON.parse(fs.readFileSync(styleFile, 'utf8'));
if (show3d === '1') {
  for (const l of style.layers) {
    if (l.id.startsWith('building-3d')) l.layout = { ...(l.layout || {}), visibility: 'visible' };
    if (l.id === 'building-2d') l.layout = { ...(l.layout || {}), visibility: 'none' };
  }
}
const lib = fs.readFileSync(path.join(here, 'node_modules/maplibre-gl/dist/maplibre-gl.js'), 'utf8');
const css = fs.readFileSync(path.join(here, 'node_modules/maplibre-gl/dist/maplibre-gl.css'), 'utf8');
const html = `<!doctype html><html><head><style>${css}
html,body,#m{margin:0;width:412px;height:700px}</style></head>
<body><div id="m"></div><script>${lib}</script><script>
window.done = false;
const map = new maplibregl.Map({
  container: 'm', style: ${JSON.stringify(style)},
  center: [${Number(lng)}, ${Number(lat)}], zoom: ${Number(zoom)}, pitch: ${Number(pitch)},
  attributionControl: false, canvasContextAttributes: {preserveDrawingBuffer: true},
});
map.on('error', (e) => console.log('MAPERR ' + (e.error && e.error.message)));
map.once('idle', () => { window.done = true; });
</script></body></html>`;

const browser = await chromium.launch({
  args: ['--use-gl=angle', '--use-angle=swiftshader', '--enable-unsafe-swiftshader'],
});
try {
  const page = await browser.newPage({ viewport: { width: 412, height: 700 } });
  page.on('console', (m) => { if (m.text().startsWith('MAPERR')) console.error(m.text()); });
  await page.setContent(html);
  await page.waitForFunction(() => window.done, null, { timeout: 90000 });
  await page.screenshot({ path: out });
  console.log(out);
} finally {
  await browser.close();
}
