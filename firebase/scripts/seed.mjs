// Emulator'e seed kullanıcıları ve verileri yazar.
// Kullanım:  npm run seed  [-- --lat 39.93 --lng 32.85]
import {
  Timestamp,
  centerFromArgs,
  connect,
  emailLookupKey,
  hexToArgb,
  movementAt,
  offsetMeters,
  phoneLookupKey,
  seed,
  userById,
} from './common.mjs';

const { db, auth } = connect();
const center = centerFromArgs();

async function upsertAuthUser(u) {
  const data = {
    uid: u.uid,
    email: u.email,
    password: seed.password,
    displayName: u.name,
    phoneNumber: u.phone,
    emailVerified: true,
  };
  try {
    await auth.getUser(u.uid);
    await auth.updateUser(u.uid, data);
  } catch {
    await auth.createUser(data);
  }
}

async function main() {
  console.log(`Seed merkezi: ${center.lat}, ${center.lng}`);
  for (const u of seed.users) await upsertAuthUser(u);

  const batch = db.batch();
  for (const u of seed.users) {
    // Profilde e-posta/telefon yok; arkadaş bulma lookup/ özetleriyle (D37).
    batch.set(db.doc(`users/${u.uid}`), {
      displayName: u.name,
      displayNameLower: u.name.toLowerCase(),
      emoji: u.emoji,
      color: hexToArgb(u.color),
      ghost: !!u.ghost,
    });
    batch.set(db.doc(`lookup/${emailLookupKey(u.email)}`), { uid: u.uid });
    batch.set(db.doc(`lookup/${phoneLookupKey(u.phone)}`), { uid: u.uid });
  }
  const hidden = new Set((seed.hidden ?? []).map(([a, b]) => `${a}>${b}`));
  for (const [a, b] of seed.friendships) {
    batch.set(db.doc(`users/${a}/friends/${b}`), {
      since: Timestamp.now(),
      shareLocation: !hidden.has(`${a}>${b}`),
    });
    batch.set(db.doc(`users/${b}/friends/${a}`), {
      since: Timestamp.now(),
      shareLocation: !hidden.has(`${b}>${a}`),
    });
  }
  for (const [from, to] of seed.requests ?? []) {
    batch.set(db.doc(`friendRequests/${from}_${to}`), {
      from,
      to,
      fromName: userById(from).name,
      toName: userById(to).name,
      createdAt: Timestamp.now(),
    });
  }
  for (const m of seed.meetups ?? []) {
    const p = offsetMeters(center, m.offset[0], m.offset[1]);
    const invitees = [...new Set([m.owner, ...m.invitees])];
    batch.set(db.doc(`meetups/${m.id}`), {
      ownerId: m.owner,
      ownerName: userById(m.owner).name,
      title: m.title,
      lat: p.lat,
      lng: p.lng,
      createdAt: Timestamp.now(),
      expiresAt: Timestamp.fromMillis(Date.now() + m.hours * 3600e3),
      active: true,
      invitees,
      participants: Object.fromEntries(
        invitees.map((u) => [u, u === m.owner || m.accepted.includes(u) ? 'accepted' : 'invited']),
      ),
      progress: {},
    });
    // Buluşma sohbetindeki örnek mesajlar (D122).
    for (const [i, msg] of (m.messages ?? []).entries()) {
      batch.set(db.doc(`meetups/${m.id}/messages/seed${i}`), {
        from: msg.from,
        name: userById(msg.from).name,
        text: msg.text,
        createdAt: Timestamp.fromMillis(Date.now() - (msg.minutesAgo ?? 0) * 60e3),
        expireAt: Timestamp.fromMillis(Date.now() + m.hours * 3600e3 + 86400e3),
      });
    }
  }
  // Birebir sohbet örnekleri ve iki tarafın sohbet dizini (D130). Sohbet
  // kimliği uygulamadaki DirectChatRepository.chatId ile aynı: küçükten büyüğe.
  for (const c of seed.chats ?? []) {
    const [a, b] = c.with;
    const cid = a < b ? `${a}~${b}` : `${b}~${a}`;
    const week = Date.now() + 7 * 86400e3;
    for (const [i, msg] of (c.messages ?? []).entries()) {
      batch.set(db.doc(`chats/${cid}/messages/seed${i}`), {
        from: msg.from,
        to: msg.from === a ? b : a,
        name: userById(msg.from).name,
        text: msg.text,
        createdAt: Timestamp.fromMillis(Date.now() - (msg.minutesAgo ?? 0) * 60e3),
        expireAt: Timestamp.fromMillis(week),
      });
    }
    const last = (c.messages ?? []).at(-1);
    if (!last) continue;
    const thread = {
      at: Timestamp.fromMillis(Date.now() - (last.minutesAgo ?? 0) * 60e3),
      from: last.from,
      expireAt: Timestamp.fromMillis(week),
    };
    batch.set(db.doc(`users/${a}/threads/${b}`), thread);
    batch.set(db.doc(`users/${b}/threads/${a}`), thread);
  }
  // "Ne yapıyorum" durumları (D53). Emojiler lib/data/models/user_status.dart ile aynı.
  const presetEmoji = {
    reading: '📖', studying: '📚', eating: '🍔', coffee: '☕',
    working: '💼', sport: '🏃', available: '🙋', alone: '🎧',
  };
  for (const st of seed.statuses ?? []) {
    batch.set(db.doc(`statuses/${st.uid}`), {
      emoji: presetEmoji[st.preset] ?? '💬',
      ...(st.preset ? { preset: st.preset } : {}),
      ...(st.text ? { text: st.text } : {}),
      hours: st.hours ?? 1,
      updatedAt: Timestamp.now(),
      expireAt: Timestamp.fromMillis(Date.now() + ((st.hours ?? 1) + 1) * 3600e3),
    });
  }
  for (const u of seed.users) {
    if (u.uid === seed.me || u.ghost) continue;
    const mv = movementAt(u.movement, 0);
    const p = offsetMeters(center, mv.east, mv.north);
    batch.set(db.doc(`locations/${u.uid}`), {
      lat: p.lat,
      lng: p.lng,
      accuracy: 8,
      heading: mv.heading,
      speed: mv.speed,
      updatedAt: Timestamp.now(),
      // Pil durumu (D116), seed'de varsa.
      ...(u.battery != null ? { battery: u.battery, charging: u.charging === true } : {}),
    });
  }
  await batch.commit();
  console.log(`✔ ${seed.users.length} kullanıcı, ${seed.friendships.length} arkadaşlık yazıldı.`);
  console.log(`  Giriş: demo@arkada.app / ${seed.password}  (telefon: ${userById(seed.me).phone})`);
}

main().then(() => process.exit(0), (e) => {
  console.error(e);
  process.exit(1);
});
