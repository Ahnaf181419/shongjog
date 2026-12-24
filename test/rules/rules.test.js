// Runs firestore.rules in the local Firestore emulator (Node 20+, Java 21+):
//
//     cd test/rules && npm install && npm test
//
// The project id starts with `demo-`, so nothing here can reach a real project.
import { readFileSync } from 'node:fs';
import { createHash } from 'node:crypto';
import { after, before, beforeEach, test } from 'node:test';
import {
  assertFails, assertSucceeds, initializeTestEnvironment,
} from '@firebase/rules-unit-testing';
import {
  Bytes, collection, deleteDoc, deleteField, doc, getCountFromServer, getDoc,
  getDocs, query, serverTimestamp, setDoc, setLogLevel, Timestamp, updateDoc, where,
  writeBatch,
} from 'firebase/firestore';

const NOW = '2026-12-24T10:00:00.000';
const [host, port] = (process.env.FIRESTORE_EMULATOR_HOST ?? '127.0.0.1:8089').split(':');

setLogLevel('silent'); // Refused writes are the point here.

let env, out, ana, bob, admin;

before(async () => {
  env = await initializeTestEnvironment({
    projectId: 'demo-shongjog',
    firestore: {
      host, port: Number(port),
      rules: readFileSync(new URL('../../firestore.rules', import.meta.url), 'utf8'),
    },
  });
  out = env.unauthenticatedContext().firestore();
  ana = env.authenticatedContext('ana').firestore();
  bob = env.authenticatedContext('bob').firestore();
  admin = env.authenticatedContext('boss', { admin: true, email: 'boss@example.org' }).firestore();
});
beforeEach(() => env.clearFirestore());
after(() => env.cleanup());

const yes = assertSucceeds;
const no = (p) => assertFails(p);
/** Put documents in place without asking the rules. */
const seed = (docs) => env.withSecurityRulesDisabled(async (c) => {
  for (const [path, data] of Object.entries(docs)) await setDoc(doc(c.firestore(), path), data);
});
const without = (o, ...keys) => Object.fromEntries(Object.entries(o).filter(([k]) => !keys.includes(k)));

const safety = (uid, id = 's1') => ({
  id, userId: uid, ownerUid: uid, userName: 'N', userPhone: '017', status: 'danger',
  dangerType: 'flood', note: 'n', lat: 23.8, lon: 90.4, timestamp: NOW, hopCount: 0,
});
const report = (uid, id = 'r1') => ({
  id, ownerUid: uid, reporterUid: uid, damageType: 'flood', latitude: 23.8, longitude: 90.4,
  locationLabel: 'x', description: 'y', needsHelp: true, injuredCount: 0, createdAt: NOW,
  status: 'pending',
});
const campaign = (uid, id = 'c1') => ({
  id, userId: uid, ownerUid: uid, type: 0, latitude: 23.8, longitude: 90.4, address: 'a',
  landmark: '', description: 'd', timestamp: NOW, status: 0,
});
const contact = (uid) => ({ ownerUid: uid, userName: 'N', userPhone: '017' });
const photo = (uid, size = 1000) => ({ ownerUid: uid, jpeg: Bytes.fromUint8Array(new Uint8Array(size)) });
const answer = (uid) => ({
  ownerUid: uid, question: 'q', answer: 'a', reason: 'wrong', createdAt: serverTimestamp(),
});
const broadcast = (id = 'b1') => ({ id, text: 'Flood', ts: NOW, isRead: false });
const entry = (action, target) => ({
  actorUid: 'boss', actor: 'boss@example.org', action, target, at: serverTimestamp(),
});
const receipt = (b, uid) =>
  `broadcasts/${b}/receipts/${createHash('sha256').update(`${b}:${uid}`).digest('hex')}`;

/** A decision and its log entry in one commit, as the app sends them. */
function decide(db, path, change, log, logId) {
  const b = writeBatch(db);
  if (log) b.set(doc(db, `audit_log/${logId ?? `${path.split('/')[1]}_${NOW}`}`), log);
  b.update(doc(db, path), change);
  return b.commit();
}
function send(db, data, log = entry('broadcast', data.id)) {
  const b = writeBatch(db);
  if (log) b.set(doc(db, `audit_log/${data.id}`), log);
  b.set(doc(db, `broadcasts/${data.id}`), data);
  return b.commit();
}

test('signed out: nothing at all', async () => {
  const paths = [
    'config/k', 'users/ana', 'campaigns/c1', 'campaign_contacts/c1', 'broadcasts/b1',
    receipt('b1', 'ana'), 'safety_reports/s1', 'community_reports/r1', 'report_photos/r1',
    'answer_reports/a1', 'audit_log/l1', 'anything/else',
  ];
  await seed(Object.fromEntries(paths.map((p) => [p, { ownerUid: 'ana', status: 1 }])));
  for (const p of paths) {
    await no(getDoc(doc(out, p)));
    await no(setDoc(doc(out, p), { ownerUid: 'ana' }));
    await no(deleteDoc(doc(out, p)));
  }
});

test('config: readable, written by nobody', async () => {
  await seed({ 'config/k': { v: 1 } });
  await yes(getDoc(doc(ana, 'config/k')));
  for (const db of [ana, admin]) {
    await no(setDoc(doc(db, 'config/k'), { v: 2 }));
    await no(deleteDoc(doc(db, 'config/k')));
  }
});

test('an unknown collection is closed, to an admin too', async () => {
  for (const db of [ana, admin]) {
    await no(getDoc(doc(db, 'other/x')));
    await no(setDoc(doc(db, 'other/x'), { a: 1 }));
  }
});

test('users: own row only, no role, own delete', async () => {
  const row = { uid: 'ana', name: 'Ana', lastSeen: NOW };
  const mine = doc(ana, 'users/ana');
  await no(setDoc(mine, { ...row, role: 'admin' }));
  await no(setDoc(mine, { ...row, admin: true }));
  await no(setDoc(mine, { ...row, name: 'x'.repeat(401) }));
  await yes(setDoc(mine, row));
  await no(updateDoc(mine, { role: 'admin' }));
  await no(updateDoc(mine, { admin: true }));
  await no(setDoc(doc(bob, 'users/ana'), row));
  await no(getDoc(doc(bob, 'users/ana')));
  await no(deleteDoc(doc(bob, 'users/ana')));
  await no(deleteDoc(doc(admin, 'users/ana')));
  await no(getDocs(collection(bob, 'users')));
  await yes(getDocs(collection(admin, 'users')));
  // An old row with a role: harmless, and its owner still cannot change it.
  await seed({ 'users/ana': { ...row, role: 'user' } });
  await no(updateDoc(mine, { role: 'admin' }));
  await yes(updateDoc(mine, { lastSeen: NOW }));
  await yes(deleteDoc(mine));
});

test('a role in the own row does not make an admin', async () => {
  await seed({ 'users/ana': { uid: 'ana', role: 'admin', admin: true }, 'safety_reports/s1': safety('bob') });
  await no(getDoc(doc(ana, 'safety_reports/s1')));
  await no(send(ana, broadcast()));
  // Nor does a claim that is not exactly `true`.
  const odd = env.authenticatedContext('odd', { admin: 'true' }).firestore();
  await no(getDoc(doc(odd, 'safety_reports/s1')));
});

test('campaigns: create, who reads what', async () => {
  const both = (db, c, k) => {
    const b = writeBatch(db);
    b.set(doc(db, `campaigns/${c.id}`), c);
    b.set(doc(db, `campaign_contacts/${c.id}`), k);
    return b.commit();
  };
  await yes(both(ana, campaign('ana'), contact('ana')));
  await no(both(bob, campaign('ana', 'c2'), contact('ana')));
  await no(setDoc(doc(bob, 'campaigns/c3'), { ...campaign('bob', 'c3'), status: 1 }));
  await no(setDoc(doc(bob, 'campaigns/c3'), { ...campaign('bob', 'c3'), type: 99 }));
  await no(setDoc(doc(bob, 'campaigns/c3'), { ...campaign('bob', 'c3'), userPhone: '017' }));
  await no(setDoc(doc(bob, 'campaign_contacts/c1'), contact('bob')));

  await yes(getDoc(doc(ana, 'campaigns/c1')));
  await yes(getDocs(query(collection(ana, 'campaigns'), where('ownerUid', '==', 'ana'))));
  await no(getDoc(doc(bob, 'campaigns/c1')));
  await no(getDocs(collection(bob, 'campaigns')));
  await no(getDocs(query(collection(bob, 'campaigns'), where('ownerUid', '==', 'ana'))));
  await yes(getDocs(query(collection(bob, 'campaigns'), where('status', '==', 1))));
  await yes(getDocs(collection(admin, 'campaigns')));
  await yes(getDoc(doc(ana, 'campaign_contacts/c1')));
  await no(getDoc(doc(bob, 'campaign_contacts/c1')));
  await yes(getDocs(collection(admin, 'campaign_contacts')));
});

test('campaigns: only a logged admin decision, and it may not publish a contact', async () => {
  await seed({ 'campaigns/c1': campaign('ana') });
  const change = {
    status: 1, reviewedAt: NOW, userName: deleteField(), userPhone: deleteField(),
  };
  const log = entry('campaign_approved', 'c1');
  await no(decide(ana, 'campaigns/c1', change, null));
  await no(decide(ana, 'campaigns/c1', change, { ...log, actorUid: 'ana', actor: '' }));
  await no(decide(admin, 'campaigns/c1', change, null));
  await no(decide(admin, 'campaigns/c1', change, entry('campaign_rejected', 'c1')));
  await no(decide(admin, 'campaigns/c1', { ...change, address: 'z' }, log));
  await no(decide(admin, 'campaigns/c1', { ...change, userPhone: '017' }, log));
  await no(decide(admin, 'campaigns/c1', { ...change, status: 7 }, log));
  await yes(decide(admin, 'campaigns/c1', change, log));
  await yes(getDoc(doc(bob, 'campaigns/c1')));
});

test('campaigns and contacts: deleted by the owner only', async () => {
  await seed({ 'campaigns/c1': campaign('ana'), 'campaign_contacts/c1': contact('ana') });
  for (const p of ['campaigns/c1', 'campaign_contacts/c1']) {
    await no(deleteDoc(doc(bob, p)));
    await no(deleteDoc(doc(admin, p)));
    await yes(deleteDoc(doc(ana, p)));
  }
});

test('broadcasts: admin only, logged, never changed', async () => {
  await no(send(ana, broadcast(), null));
  await no(send(ana, broadcast(), { ...entry('broadcast', 'b1'), actorUid: 'ana', actor: '' }));
  await no(send(ana, broadcast()));
  await no(send(admin, broadcast(), null));
  await no(send(admin, broadcast(), entry('broadcast', 'other')));
  await no(send(admin, { ...broadcast(), text: '' }));
  await no(send(admin, { ...broadcast(), text: 'x'.repeat(2001) }));
  await no(send(admin, { ...broadcast(), areas: [] }));
  await no(send(admin, { ...broadcast(), areas: 'Khulna' }));
  await no(send(admin, { ...broadcast(), oneIn: 'all' }));
  await no(send(admin, { ...broadcast(), oneIn: 0 }));
  await yes(send(admin, { ...broadcast('b9'), oneIn: 5 }, entry('broadcast', 'b9')));
  await no(send(admin, { ...broadcast(), areas: Array(65).fill('x') }));
  await yes(send(admin, broadcast()));
  await yes(send(admin, { ...broadcast('b2'), areas: ['Khulna', 'Satkhira'] }));
  await yes(getDocs(collection(ana, 'broadcasts')));
  for (const db of [ana, admin]) {
    await no(updateDoc(doc(db, 'broadcasts/b1'), { text: 'All clear' }));
    await no(deleteDoc(doc(db, 'broadcasts/b1')));
  }
});

test('an old log entry cannot stand in for a new action', async () => {
  await yes(setDoc(doc(admin, 'audit_log/b1'), entry('broadcast', 'b1')));
  await no(send(admin, broadcast(), null));
});

test('receipts: one per person, seen never goes back, counted by admins only', async () => {
  await seed({ 'broadcasts/b1': broadcast() });
  const mine = doc(ana, receipt('b1', 'ana'));
  await no(setDoc(doc(ana, receipt('b1', 'bob')), { seen: false }));
  await no(setDoc(doc(ana, 'broadcasts/b1/receipts/ana'), { seen: false }));
  await no(setDoc(doc(ana, receipt('nope', 'ana')), { seen: false }));
  await no(setDoc(mine, { seen: false, uid: 'ana' }));
  await no(setDoc(mine, { seen: 5 }));
  await yes(setDoc(mine, { seen: false }));
  await yes(setDoc(mine, { seen: true }));
  await yes(setDoc(mine, { seen: true }));
  await no(setDoc(mine, { seen: false }));
  await no(deleteDoc(mine));
  await no(getDoc(mine));
  await no(getDocs(collection(ana, 'broadcasts/b1/receipts')));
  await yes(setDoc(doc(bob, receipt('b1', 'bob')), { seen: false }));
  const all = collection(admin, 'broadcasts/b1/receipts');
  const count = async (q) => (await yes(getCountFromServer(q))).data().count;
  if (await count(all) !== 2) throw new Error('delivered');
  if (await count(query(all, where('seen', '==', true))) !== 1) throw new Error('seen');
});

test('safety reports: own only, never changed, not even by an admin', async () => {
  await no(setDoc(doc(bob, 'safety_reports/s1'), safety('ana')));
  await no(setDoc(doc(bob, 'safety_reports/s1'), { ...safety('bob'), userId: 'ana' }));
  await no(setDoc(doc(ana, 'safety_reports/s1'), { ...safety('ana'), status: 'x' }));
  await no(setDoc(doc(ana, 'safety_reports/s1'), { ...safety('ana'), extra: 1 }));
  await yes(setDoc(doc(ana, 'safety_reports/s1'), safety('ana')));
  await yes(getDoc(doc(ana, 'safety_reports/s1')));
  await yes(getDocs(query(collection(ana, 'safety_reports'), where('ownerUid', '==', 'ana'))));
  await no(getDoc(doc(bob, 'safety_reports/s1')));
  await no(getDocs(collection(bob, 'safety_reports')));
  await no(getDocs(query(collection(bob, 'safety_reports'), where('ownerUid', '==', 'ana'))));
  await yes(getDocs(collection(admin, 'safety_reports')));
  for (const db of [ana, bob, admin]) {
    await no(updateDoc(doc(db, 'safety_reports/s1'), { status: 'safe' }));
  }
  await no(deleteDoc(doc(bob, 'safety_reports/s1')));
  await no(deleteDoc(doc(admin, 'safety_reports/s1')));
  await yes(deleteDoc(doc(ana, 'safety_reports/s1')));
});

test('damage reports: own only, reviewed only by a logged admin', async () => {
  const path = 'community_reports/r1';
  await no(setDoc(doc(bob, path), report('ana')));
  await no(setDoc(doc(bob, path), { ...report('bob'), reporterUid: 'ana' }));
  await no(setDoc(doc(ana, path), { ...report('ana'), status: 'approved' }));
  await yes(setDoc(doc(ana, path), report('ana')));
  await yes(getDoc(doc(ana, path)));
  await yes(getDocs(query(collection(ana, 'community_reports'), where('ownerUid', '==', 'ana'))));
  await no(getDoc(doc(bob, path)));
  await no(getDocs(collection(bob, 'community_reports')));
  await yes(getDocs(collection(admin, 'community_reports')));
  await yes(updateDoc(doc(ana, path), { description: 'z' }));
  await no(updateDoc(doc(ana, path), { status: 'approved' }));
  await no(updateDoc(doc(bob, path), { description: 'z' }));

  const change = { status: 'approved', reviewedAt: NOW };
  const log = entry('report_approved', 'r1');
  await no(decide(ana, path, change, { ...log, actorUid: 'ana', actor: '' }));
  await no(decide(admin, path, change, null));
  await no(decide(admin, path, change, entry('report_rejected', 'r1')));
  await no(decide(admin, path, { ...change, description: 'changed by the admin' }, log));
  await no(decide(admin, path, { status: 'approved' }, log));
  await yes(decide(admin, path, change, log));
  await no(updateDoc(doc(ana, path), { description: 'after the review' }));
  await no(deleteDoc(doc(bob, path)));
  await no(deleteDoc(doc(admin, path)));
  await yes(deleteDoc(doc(ana, path)));
});

test('photos: own report only, limited size, reporter and admins read', async () => {
  const path = 'report_photos/r1';
  await no(setDoc(doc(ana, path), photo('ana')));
  await seed({ 'community_reports/r1': report('ana') });
  await no(setDoc(doc(bob, path), photo('bob')));
  await no(setDoc(doc(bob, path), photo('ana')));
  await no(setDoc(doc(ana, path), photo('ana', 500001)));
  await no(setDoc(doc(ana, path), photo('ana', 0)));
  await no(setDoc(doc(ana, path), { ownerUid: 'ana', jpeg: 'text' }));
  await no(setDoc(doc(ana, path), { ...photo('ana'), lat: 23.8 }));
  await yes(setDoc(doc(ana, path), photo('ana', 500000)));
  await yes(getDoc(doc(ana, path)));
  await yes(getDocs(query(collection(ana, 'report_photos'), where('ownerUid', '==', 'ana'))));
  await yes(getDoc(doc(admin, path)));
  await no(getDoc(doc(bob, path)));
  await no(getDocs(collection(bob, 'report_photos')));
  for (const db of [ana, bob, admin]) await no(setDoc(doc(db, path), photo('ana', 10)));
  await no(deleteDoc(doc(bob, path)));
  await no(deleteDoc(doc(admin, path)));
  await yes(deleteDoc(doc(ana, path)));
});

test('AI answer reports: own only, checked fields, marked reviewed by a logged admin', async () => {
  const path = 'answer_reports/a1';
  const mine = doc(ana, path);
  await no(setDoc(doc(bob, path), answer('ana')));
  await no(setDoc(mine, { ...answer('ana'), question: 'x'.repeat(501) }));
  await no(setDoc(mine, { ...answer('ana'), answer: 'x'.repeat(4001) }));
  await no(setDoc(mine, { ...answer('ana'), reason: 'because' }));
  await no(setDoc(mine, { ...answer('ana'), createdAt: Timestamp.fromMillis(0) }));
  await no(setDoc(mine, { ...answer('ana'), reviewedAt: NOW }));
  await no(setDoc(mine, without(answer('ana'), 'question')));
  await yes(setDoc(mine, { ...answer('ana'), question: 'x'.repeat(500), answer: 'x'.repeat(4000) }));
  await yes(getDoc(mine));
  await no(getDoc(doc(bob, path)));
  await no(getDocs(collection(bob, 'answer_reports')));
  await yes(getDocs(collection(admin, 'answer_reports')));
  await no(updateDoc(mine, { question: 'other' }));
  await no(updateDoc(mine, { reviewedAt: NOW }));

  const log = entry('answer_reviewed', 'a1');
  await no(decide(admin, path, { reviewedAt: NOW }, null));
  await no(decide(admin, path, { reviewedAt: NOW, answer: 'z' }, log));
  await yes(decide(admin, path, { reviewedAt: NOW }, log));
  await no(deleteDoc(doc(bob, path)));
  await no(deleteDoc(doc(admin, path)));
  await yes(deleteDoc(mine));
});

test('audit log: admins add under their own name, nobody changes it', async () => {
  const add = (db, data, id = 'l1') => setDoc(doc(db, `audit_log/${id}`), data);
  const good = { ...entry('export', 'safety_reports'), detail: '12' };
  await no(add(ana, good));
  await no(add(ana, { ...good, actorUid: 'ana', actor: '' }));
  await no(add(admin, { ...good, actorUid: 'ana' }));
  await no(add(admin, { ...good, actor: 'else@example.org' }));
  await no(add(admin, { ...good, at: Timestamp.fromMillis(0) }));
  await no(add(admin, { ...good, action: 'role_granted' }));
  await no(add(admin, { ...good, detail: 'x'.repeat(501) }));
  await no(add(admin, { ...good, more: 1 }));
  await yes(add(admin, good));
  await yes(getDocs(collection(admin, 'audit_log')));
  await no(getDoc(doc(ana, 'audit_log/l1')));
  await no(getDocs(collection(ana, 'audit_log')));
  for (const db of [ana, admin]) {
    await no(updateDoc(doc(db, 'audit_log/l1'), { detail: 'x' }));
    await no(add(db, good));
    await no(deleteDoc(doc(db, 'audit_log/l1')));
  }
});
