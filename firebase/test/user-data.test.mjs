// Yönetici silme betiğinin testi (D76): scripts/user-data.mjs.
// Kural testleriyle aynı emulator'de ama ayrı projede (demo-arkada-admin):
// iki dosya paralel koşarken birbirinin verisini silmesin.
import assert from 'node:assert/strict';
import { after, before, beforeEach, describe, test } from 'node:test';

import { deleteApp, initializeApp } from 'firebase-admin/app';
import { getFirestore, Timestamp } from 'firebase-admin/firestore';

import { deleteUserData, planUserDeletion } from '../scripts/user-data.mjs';

process.env.FIRESTORE_EMULATOR_HOST ??= '127.0.0.1:8080';
const PROJECT = 'demo-arkada-admin';
let app;
let db;

before(() => {
  app = initializeApp({ projectId: PROJECT }, 'user-data-test');
  db = getFirestore(app);
});

after(async () => {
  await deleteApp(app);
});

async function clear() {
  const host = process.env.FIRESTORE_EMULATOR_HOST;
  const res = await fetch(
    `http://${host}/emulator/v1/projects/${PROJECT}/databases/(default)/documents`,
    { method: 'DELETE' },
  );
  assert.ok(res.ok, `emulator temizlenemedi: ${res.status}`);
}

const now = Timestamp.now();
const loc = { lat: 41, lng: 29, accuracy: 5, heading: 0, speed: 0, updatedAt: now };

// A: silinecek kişi. B: karşılıklı arkadaş. C: tek yönlü kalıntı (C'nin listesinde A
// var, A'nınkinde C yok). D: A'yı engellemiş ve şikâyet etmiş. E: ilgisiz arkadaş.
async function seed() {
  const w = db.batch();
  const set = (path, data) => w.set(db.doc(path), data);
  for (const u of ['A', 'B', 'C', 'D', 'E']) set(`users/${u}`, { name: u });
  set('users/A/friends/B', { since: now, shareLocation: true });
  set('users/B/friends/A', { since: now, shareLocation: true });
  set('users/C/friends/A', { since: now, shareLocation: true });
  set('users/D/friends/E', { since: now, shareLocation: true });
  set('users/E/friends/D', { since: now, shareLocation: true });
  set('users/A/private/consent', { version: 4 });
  set('users/A/blocked/D', { at: now });
  set('users/D/blocked/A', { at: now });
  set('locations/A', loc);
  set('locations/B', loc);
  set('statuses/A', { text: 'müsait' });
  set('statuses/A/replies/B', { at: now });
  set('statuses/B', { text: 'okuyorum' });
  set('statuses/B/replies/A', { at: now });
  set('statuses/D', { text: 'yalnız' });
  set('statuses/D/replies/E', { at: now });
  set('friendRequests/A_D', { from: 'A', to: 'D' });
  set('friendRequests/E_A', { from: 'E', to: 'A' });
  set('friendRequests/D_E', { from: 'D', to: 'E' });
  set('meetups/m1', { ownerId: 'A', invitees: ['A', 'B'], participants: { A: 'accepted', B: 'invited' } });
  set('meetups/m2', {
    ownerId: 'B',
    invitees: ['B', 'A', 'E'],
    participants: { B: 'accepted', A: 'accepted', E: 'invited' },
    progress: { A: { distanceM: 10, etaS: 5 }, B: { distanceM: 20, etaS: 9 } },
    arrivals: { A: now },
  });
  // Buluşma sohbeti (D122): A'nın buluşmasında B yazmış, B'ninkinde A ve E.
  set('meetups/m1/messages/x1', { from: 'B', text: 'b' });
  set('meetups/m2/messages/x2', { from: 'A', text: 'a' });
  set('meetups/m2/messages/x3', { from: 'E', text: 'e' });
  // Birebir sohbet (D130): A ile B yazışmış; D ile E'nin sohbeti ayrı.
  set('chats/A~B/messages/d1', { from: 'A', to: 'B', text: 'a' });
  set('chats/A~B/messages/d2', { from: 'B', to: 'A', text: 'b' });
  set('chats/D~E/messages/d3', { from: 'D', to: 'E', text: 'd' });
  set('users/A/threads/B', { at: now, from: 'B' });
  set('users/B/threads/A', { at: now, from: 'B' });
  set('users/D/threads/E', { at: now, from: 'D' });
  set('invites/a1', { ownerUid: 'A' });
  set('invites/b1', { ownerUid: 'B' });
  set('lookup/ka', { uid: 'A' });
  set('lookup/kb', { uid: 'B' });
  set('reports/r1', { from: 'A', target: 'D' });
  set('reports/r2', { from: 'D', target: 'A' });
  await w.commit();
}

const exists = async (path) => (await db.doc(path).get()).exists;

describe('yönetici silme betiği', () => {
  beforeEach(async () => {
    await clear();
    await seed();
  });

  test('plan her şeyi bulur, hiçbir şeyi değiştirmez', async () => {
    const plan = await planUserDeletion(db, 'A');
    assert.deepEqual(plan.counts, {
      friends: 1,
      oneWayLeftovers: 1,
      requests: 2,
      meetupsOwned: 1,
      meetupsToLeave: 1,
      invites: 1,
      lookups: 1,
      replies: 2,
      messages: 2,
      directMessages: 1,
      threads: 2,
      privateDocs: 1,
      blocked: 1,
      reportsFrom: 1,
    });
    assert.ok(plan.hasProfile && plan.hasLocation && plan.hasStatus);
    assert.ok(await exists('users/A'));
    assert.ok(await exists('users/C/friends/A'));
    assert.ok(await exists('meetups/m1'));
  });

  test('silme: kişinin bütün izi gider, başkalarının verisi kalır', async () => {
    await deleteUserData(db, 'A');
    for (const gone of [
      'users/A', 'users/A/friends/B', 'users/A/private/consent', 'users/A/blocked/D',
      'users/B/friends/A', 'users/C/friends/A',
      'locations/A', 'statuses/A', 'statuses/A/replies/B', 'statuses/B/replies/A',
      'friendRequests/A_D', 'friendRequests/E_A', 'meetups/m1',
      'invites/a1', 'lookup/ka', 'reports/r1',
      'meetups/m1/messages/x1', 'meetups/m2/messages/x2',
      'chats/A~B/messages/d1', 'users/A/threads/B', 'users/B/threads/A',
    ]) {
      assert.equal(await exists(gone), false, `${gone} kalmamalı`);
    }
    for (const kept of [
      'users/B', 'users/C', 'users/D', 'users/D/friends/E', 'users/E/friends/D',
      'users/D/blocked/A', 'reports/r2',
      'locations/B', 'statuses/B', 'statuses/D', 'statuses/D/replies/E',
      'friendRequests/D_E', 'invites/b1', 'lookup/kb', 'meetups/m2',
      'meetups/m2/messages/x3',
      'chats/A~B/messages/d2', 'chats/D~E/messages/d3', 'users/D/threads/E',
    ]) {
      assert.ok(await exists(kept), `${kept} kalmalı`);
    }
    const m2 = (await db.doc('meetups/m2').get()).data();
    assert.deepEqual(m2.invitees, ['B', 'E']);
    assert.deepEqual(Object.keys(m2.participants).sort(), ['B', 'E']);
    assert.deepEqual(Object.keys(m2.progress), ['B']);
    assert.deepEqual(m2.arrivals, {});
    assert.equal(m2.ownerId, 'B');

    const afterPlan = await planUserDeletion(db, 'A');
    assert.ok(Object.values(afterPlan.counts).every((n) => n === 0), JSON.stringify(afterPlan.counts));
    assert.ok(!afterPlan.hasProfile && !afterPlan.hasLocation && !afterPlan.hasStatus);
  });

  test('profili zaten silinmiş kişinin kalıntıları da temizlenir', async () => {
    await db.doc('users/A').delete();
    await deleteUserData(db, 'A');
    assert.equal(await exists('users/A/friends/B'), false);
    assert.equal(await exists('users/C/friends/A'), false);
    assert.equal(await exists('locations/A'), false);
  });

  test('geçersiz uid reddedilir (yol enjeksiyonu yok)', async () => {
    await assert.rejects(planUserDeletion(db, ''), /Geçersiz uid/);
    await assert.rejects(planUserDeletion(db, 'A/friends'), /Geçersiz uid/);
    await assert.rejects(planUserDeletion(db, undefined), /Geçersiz uid/);
  });
});
