// Emulator'de sahte arkadaşları hareket ettirir; botlara gelen arkadaşlık
// isteklerini ve buluşma davetlerini otomatik kabul eder.
// Kullanım:  npm run simulate  [-- --lat 39.93 --lng 32.85 --tick 3]
import {
  Timestamp,
  bots,
  centerFromArgs,
  connect,
  haversine,
  movementAt,
  offsetMeters,
  seed,
} from './common.mjs';

const { db } = connect();
const center = centerFromArgs();
const tickIdx = process.argv.indexOf('--tick');
const tickS = tickIdx >= 0 ? Number(process.argv[tickIdx + 1]) : 3;
const start = Date.now();
const botIds = new Set(bots().map((b) => b.uid));
const handled = new Set();

function botPosition(u, t) {
  const mv = movementAt(u.movement, t);
  return { ...offsetMeters(center, mv.east, mv.north), mv };
}

async function tick() {
  const t = (Date.now() - start) / 1000;
  const batch = db.batch();
  for (const u of bots()) {
    if (u.ghost) continue;
    const p = botPosition(u, t);
    batch.set(db.doc(`locations/${u.uid}`), {
      lat: p.lat,
      lng: p.lng,
      accuracy: 8,
      heading: p.mv.heading,
      speed: p.mv.speed,
      updatedAt: Timestamp.now(),
      // Pil durumu (D116), seed'de varsa.
      ...(u.battery != null ? { battery: u.battery, charging: u.charging === true } : {}),
    });
  }
  await batch.commit();

  // Buluşmalar: davetleri kabul et, mesafe/ETA yayınla
  const meetups = await db.collection('meetups').where('active', '==', true).get();
  for (const doc of meetups.docs) {
    const m = doc.data();
    const created = m.createdAt?.toMillis?.() ?? 0;
    const updates = {};
    for (const uid of m.invitees ?? []) {
      if (!botIds.has(uid)) continue;
      const status = uid === m.ownerId ? 'accepted' : m.participants?.[uid] ?? 'invited';
      if (status === 'invited' && Date.now() - created > 5000) {
        updates[`participants.${uid}`] = 'accepted';
      }
      if (status === 'accepted') {
        const u = seed.users.find((x) => x.uid === uid);
        if (u.ghost) continue;
        const d = haversine(botPosition(u, t), { lat: m.lat, lng: m.lng }) * 1.3;
        updates[`progress.${uid}`] = {
          distanceM: d,
          etaS: d / 1.4,
          updatedAt: Timestamp.now(),
          arrived: d < 40,
        };
      }
    }
    if (Object.keys(updates).length) await doc.ref.update(updates);
  }
}

// Botlara gelen arkadaşlık isteklerini 4 sn sonra kabul et
db.collection('friendRequests').onSnapshot((snap) => {
  for (const d of snap.docs) {
    const r = d.data();
    if (!botIds.has(r.to) || handled.has(d.id)) continue;
    handled.add(d.id);
    setTimeout(async () => {
      const still = await d.ref.get();
      if (!still.exists) return;
      const b = db.batch();
      b.set(db.doc(`users/${r.to}/friends/${r.from}`), { since: Timestamp.now(), shareLocation: true });
      b.set(db.doc(`users/${r.from}/friends/${r.to}`), { since: Timestamp.now(), shareLocation: true });
      b.delete(d.ref);
      await b.commit();
      console.log(`🤝 ${r.to} isteği kabul etti (${r.fromName})`);
    }, 4000);
  }
});

console.log(`Simülasyon başladı (merkez ${center.lat}, ${center.lng}, her ${tickS} sn). Durdurmak için Ctrl+C.`);
await tick();
setInterval(() => tick().catch((e) => console.error(e.message)), tickS * 1000);
