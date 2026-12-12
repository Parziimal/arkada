// Firestore kural kapsamı denetimi (D102). Kural testlerinden hemen sonra,
// emulator açıkken çalışır (`npm run test:rules` ikisini birlikte yapar).
//
// Emulator'ün kapsam raporundaki her ifade için bakar:
// - Hiç değerlendirilmemiş ifade: o kural dalı hiç denenmemiş.
// - Hep aynı sonucu veren mantıksal ifade (hep doğru ya da hep yanlış): dalın
//   öbür yüzü denenmemiş; ör. `signedIn()` yalnız giriş yapmış kullanıcıyla.
// Biri bile varsa satır ve ifadeyi yazar, 1 ile çıkar.
//
// Ortam: RULES_PROJECT (varsayılan demo-arkada-rules, testlerin proje kimliği),
// FIRESTORE_EMULATOR_HOST (emulators:exec ayarlar; varsayılan 127.0.0.1:8080).
const host = process.env.FIRESTORE_EMULATOR_HOST || '127.0.0.1:8080';
const project = process.env.RULES_PROJECT || 'demo-arkada-rules';
const url = `http://${host}/emulator/v1/projects/${project}:ruleCoverage`;

const res = await fetch(url);
if (!res.ok) {
  console.error(`Kural kapsamı alınamadı (${res.status}): ${url}`);
  process.exit(1);
}
const { rules, report } = await res.json();
const src = rules.files[0].content;
const lines = src.split('\n');
const lineStart = [0];
for (const l of lines) lineStart.push(lineStart.at(-1) + l.length + 1);

// Konum satır/sütundan hesaplanır: ofsetler bayt, kaynakta Türkçe yorumlar var.
const text = (n) => {
  const p = n.sourcePosition;
  const start = lineStart[p.line - 1] + p.column - 1;
  return src.slice(start, start + (p.endOffset - p.currentOffset)).replace(/\s+/g, ' ');
};

const never = [];
const oneSided = [];
const walk = (n, parentRan) => {
  if (!n.values) {
    if (parentRan) never.push(n);
    return;
  }
  const bools = new Set(n.values.filter((v) => 'boolValue' in v.value).map((v) => v.value.boolValue));
  const other = n.values.some((v) => !('boolValue' in v.value));
  if (bools.size === 1 && !other) oneSided.push([n, [...bools][0]]);
  for (const c of n.children ?? []) walk(c, true);
};
for (const n of report) walk(n, true);

let nodes = 0;
const count = (n) => { nodes++; (n.children ?? []).forEach(count); };
report.forEach(count);

if (never.length === 0 && oneSided.length === 0) {
  console.log(`Kural kapsamı tam: ${nodes} ifadenin hepsi denendi, mantıksal ifadeler iki yönde de.`);
  process.exit(0);
}
const where = (n) => `firestore.rules:${n.sourcePosition.line}:${n.sourcePosition.column}`;
for (const n of never) console.error(`Hiç denenmedi      ${where(n)}  ${text(n).slice(0, 100)}`);
for (const [n, v] of oneSided) {
  console.error(`Hep ${v ? 'doğru' : 'yanlış'}${v ? ' ' : ''}         ${where(n)}  ${text(n).slice(0, 100)}`);
}
console.error(
  `\nKural kapsamı eksik: ${never.length} ifade hiç denenmedi, ${oneSided.length} ifade hep aynı sonucu verdi. ` +
  `Eksik yön için test ekle (firebase/test/firestore.rules.test.mjs). Görsel rapor: ` +
  `http://${host}/emulator/v1/projects/${project}:ruleCoverage.html`,
);
process.exit(1);
