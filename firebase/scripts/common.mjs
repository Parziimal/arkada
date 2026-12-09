// Ortak yardımcılar: seed verisi (tek kaynak: assets/seed/seed_data.json),
// hareket desenleri ve emulator bağlantısı.
import { createHash } from 'node:crypto';
import { readFileSync } from 'node:fs';

import { initializeApp } from 'firebase-admin/app';
import { getAuth } from 'firebase-admin/auth';
import { getFirestore, Timestamp } from 'firebase-admin/firestore';

export const seed = JSON.parse(
  readFileSync(new URL('../../assets/seed/seed_data.json', import.meta.url), 'utf8'),
);

export function connect() {
  process.env.FIRESTORE_EMULATOR_HOST ??= '127.0.0.1:8080';
  process.env.FIREBASE_AUTH_EMULATOR_HOST ??= '127.0.0.1:9099';
  const app = initializeApp({ projectId: process.env.GCLOUD_PROJECT ?? 'demo-arkada' });
  return { db: getFirestore(app), auth: getAuth(app) };
}

/** Komut satırı: --lat 39.93 --lng 32.85 ile merkez değiştirilebilir. */
export function centerFromArgs() {
  const args = process.argv.slice(2);
  const get = (k) => {
    const i = args.indexOf(`--${k}`);
    return i >= 0 ? Number(args[i + 1]) : undefined;
  };
  const lat = get('lat');
  const lng = get('lng');
  return lat !== undefined && lng !== undefined ? { lat, lng } : seed.center;
}

export function offsetMeters(center, east, north) {
  const r = 6371000;
  const dLat = (north / r) * (180 / Math.PI);
  const dLng = (east / (r * Math.cos((center.lat * Math.PI) / 180))) * (180 / Math.PI);
  return { lat: center.lat + dLat, lng: center.lng + dLng };
}

export function haversine(a, b) {
  const rad = (d) => (d * Math.PI) / 180;
  const dLat = rad(b.lat - a.lat);
  const dLng = rad(b.lng - a.lng);
  const h = Math.sin(dLat / 2) ** 2 + Math.cos(rad(a.lat)) * Math.cos(rad(b.lat)) * Math.sin(dLng / 2) ** 2;
  return 2 * 6371000 * Math.asin(Math.min(1, Math.sqrt(h)));
}

/** lib/demo/seed_data.dart içindeki Movement.at ile aynı. */
export function movementAt(m = { type: 'stationary' }, t) {
  const off = m.offset ?? [0, 0];
  if (m.type === 'circle') {
    const w = (2 * Math.PI) / (m.periodS ?? 600);
    const a = w * t;
    return {
      east: off[0] + m.radiusM * Math.cos(a),
      north: off[1] + m.radiusM * Math.sin(a),
      speed: m.radiusM * w,
      heading: ((90 - ((a * 180) / Math.PI + 90)) % 360 + 360) % 360,
    };
  }
  if (m.type === 'line') {
    const period = m.periodS ?? 600;
    const phase = (t % period) / period;
    const f = phase < 0.5 ? phase * 2 : 2 - phase * 2;
    const dx = m.to[0] - m.from[0];
    const dy = m.to[1] - m.from[1];
    const heading = ((Math.atan2(dx, dy) * 180) / Math.PI + 360) % 360;
    return {
      east: m.from[0] + dx * f,
      north: m.from[1] + dy * f,
      speed: (2 * Math.hypot(dx, dy)) / period,
      heading: phase < 0.5 ? heading : (heading + 180) % 360,
    };
  }
  return { east: off[0], north: off[1], speed: 0, heading: 0 };
}

export const userById = (uid) => seed.users.find((u) => u.uid === uid);
export const bots = () => seed.users.filter((u) => u.uid !== seed.me);
export { Timestamp };

export function hexToArgb(hex) {
  const h = hex.replace('#', '');
  return parseInt(h.length === 6 ? `FF${h}` : h, 16);
}

// Arkadaş bulma anahtarları: lib/data/models/contact_lookup.dart ve
// firestore.rules ile aynı (sha256, küçük harf hex). Seed telefonları E.164.
const sha256 = (s) => createHash('sha256').update(s, 'utf8').digest('hex');
export const emailLookupKey = (email) => `e_${sha256(email.trim().toLowerCase())}`;
export const phoneLookupKey = (phone) => `p_${sha256(phone.replace(/[^0-9+]/g, ''))}`;
