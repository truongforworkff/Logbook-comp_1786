import { before, after, beforeEach, test } from 'node:test';
import assert from 'node:assert/strict';
import { readFileSync } from 'node:fs';
import { initializeTestEnvironment, assertFails, assertSucceeds } from '@firebase/rules-unit-testing';
import { doc, getDoc, setDoc, deleteDoc, getDocs, collection, serverTimestamp, writeBatch } from 'firebase/firestore';

let env;
const writeKey = '1'.repeat(64);
const sourceId = '591a501e-6b26-47c7-bfe4-3410ff637653';
const data = (revision = 1) => ({
  schemaVersion: 1, sourceId, revision, events: [], updatedAt: serverTimestamp(),
});
const receipt = (catalog, key = writeKey) => ({
  writeKey: key, sourceId: catalog.sourceId, revision: catalog.revision, updatedAt: serverTimestamp(),
});
const publish = (db, catalog = data(), key = writeKey) => {
  const batch = writeBatch(db);
  batch.set(doc(db, 'sync_writes/current'), receipt(catalog, key));
  batch.set(doc(db, 'catalogues/main'), catalog);
  return batch.commit();
};
before(async () => {
  env = await initializeTestEnvironment({
    projectId: 'demo-eventa',
    firestore: { host: '127.0.0.1', port: 8086, rules: readFileSync('firestore.rules', 'utf8') },
  });
});
after(async () => env?.cleanup());
beforeEach(async () => {
  await env.clearFirestore();
  await env.withSecurityRulesDisabled(async context => {
    await setDoc(doc(context.firestore(), 'sync_config/publisher'), { writeKey });
    await setDoc(doc(context.firestore(), 'users/admin'), { name: 'Admin', role: 'admin' });
  });
});
test('Existing Admin receipt still syncs; public catalog contains no credential', async () => {
  const db = env.authenticatedContext('admin').firestore();
  await assertSucceeds(publish(db));
  const snapshot = await assertSucceeds(getDoc(doc(db, 'catalogues/main')));
  assert.equal(snapshot.data().revision, 1);
  assert.equal(snapshot.data().writeKey, undefined);
  await assertFails(getDocs(collection(db, 'catalogues')));
  await assertFails(getDoc(doc(db, 'sync_writes/current')));
  await assertFails(getDoc(doc(db, 'sync_config/publisher')));
});
test('missing or wrong private configuration cannot write, even with an old signed-in account', async () => {
  const visitor = env.unauthenticatedContext().firestore();
  await assertFails(setDoc(doc(visitor, 'catalogues/main'), data()));
  await assertFails(publish(visitor, data(), '2'.repeat(64)));
  const oldUser = env.authenticatedContext('former-user').firestore();
  await assertFails(setDoc(doc(oldUser, 'catalogues/main'), data()));
  await assertFails(setDoc(doc(oldUser, 'admins/former-user'), { enabled: true }));
  await assertFails(setDoc(doc(oldUser, 'sync_config/publisher'), { writeKey: '2'.repeat(64) }));
});
test('receipt must be fresh, match the catalog and commit atomically', async () => {
  const db = env.authenticatedContext('admin').firestore();
  await assertFails(setDoc(doc(db, 'sync_writes/current'), receipt(data())));
  await assertSucceeds(publish(db));
  await assertFails(setDoc(doc(db, 'catalogues/main'), data(2)));
  for (const patch of [{ revision: 3 }, { sourceId: 'different-source-36-characters-long-x' }, { updatedAt: 'fake' }]) {
    const batch = writeBatch(db);
    batch.set(doc(db, 'sync_writes/current'), { ...receipt(data(2)), ...patch });
    batch.set(doc(db, 'catalogues/main'), data(2));
    await assertFails(batch.commit());
  }
  assert.equal((await getDoc(doc(db, 'catalogues/main'))).data().revision, 1);
});
test('stale snapshots, other local databases and deletion remain blocked', async () => {
  const db = env.authenticatedContext('admin').firestore();
  await assertSucceeds(publish(db, data(5)));
  await assertFails(publish(db, data(4)));
  await assertFails(publish(db, data(5)));
  await assertFails(publish(db, { ...data(6), sourceId: 'different-source-36-characters-long-x' }));
  await assertSucceeds(publish(db, data(6)));
  await assertFails(deleteDoc(doc(db, 'catalogues/main')));
  await assertFails(deleteDoc(doc(db, 'sync_writes/current')));
});
test('schema, size and unrelated paths are enforced', async () => {
  const db = env.authenticatedContext('admin').firestore();
  for (const patch of [
    { revision: -1 }, { revision: 1.5 }, { schemaVersion: 2 }, { events: {} },
    { events: Array.from({ length: 101 }, () => ({})) }, { updatedAt: 'fake' },
    { sourceId: '' }, { privileged: true },
  ]) await assertFails(publish(db, { ...data(), ...patch }));
  await assertFails(getDoc(doc(db, 'setup_checks/probe')));
  await assertFails(setDoc(doc(db, 'events/anything'), { name: 'outside catalog' }));
});
test('rotating the private build configuration blocks older Admin builds', async () => {
  const db = env.authenticatedContext('admin').firestore();
  await assertSucceeds(publish(db));
  await env.withSecurityRulesDisabled(async context => {
    await setDoc(doc(context.firestore(), 'sync_config/publisher'), { writeKey: '2'.repeat(64) });
  });
  await assertFails(publish(db, data(2)));
  await assertSucceeds(publish(db, data(2), '2'.repeat(64)));
});

const person = uid => env.authenticatedContext(uid).firestore();
const adminDb = () => person('admin');
const token = 'a'.repeat(64);
async function setupGroup() {
  const admin = adminDb();
  await setDoc(doc(admin, 'groups/event-1'), { name: 'Event', enabled: true, managers: ['manager'] });
  await setDoc(doc(admin, `invites/${token}`), { groupId: 'event-1' });
  for (const [uid, role] of [['alice', 'participant'], ['bob', 'speaker'], ['manager', 'manager']]) {
    await env.withSecurityRulesDisabled(async context => setDoc(doc(context.firestore(), `users/${uid}`), { name: uid, role }));
  }
}
const message = (senderId, kind = 'message') => ({ senderId, text: 'Hello', kind, sentAt: serverTimestamp() });
test('signup cannot request elevated roles or self-promote; only Admin assigns roles', async () => {
  const alice = person('alice');
  await assertFails(setDoc(doc(alice, 'users/alice'), { name: 'Alice', role: 'admin' }));
  await assertSucceeds(setDoc(doc(alice, 'users/alice'), { name: 'Alice', role: 'participant' }));
  await assertFails(setDoc(doc(alice, 'users/alice'), { name: 'Alice', role: 'manager' }));
  await assertSucceeds(setDoc(doc(adminDb(), 'users/alice'), { name: 'Alice', role: 'speaker' }));
  await assertFails(getDoc(doc(person('bob'), 'users/alice')));
});
test('private messages are isolated by owner and sender identity cannot be forged', async () => {
  const alice = person('alice');
  await assertSucceeds(setDoc(doc(alice, 'conversations/alice'), {}));
  await assertSucceeds(setDoc(doc(alice, 'conversations/alice/messages/one'), message('alice')));
  await assertFails(getDoc(doc(person('bob'), 'conversations/alice/messages/one')));
  await assertFails(setDoc(doc(alice, 'conversations/alice/messages/spoof'), message('admin')));
  await assertSucceeds(setDoc(doc(adminDb(), 'conversations/alice/messages/reply'), message('admin')));
  await assertFails(getDoc(doc(env.unauthenticatedContext().firestore(), 'conversations/alice/messages/reply')));
});
test('event invitations gate membership; announcements require assigned manager or Admin', async () => {
  await setupGroup();
  const alice = person('alice'), manager = person('manager');
  await assertFails(setDoc(doc(alice, 'groups/event-1/messages/early'), message('alice')));
  await assertFails(setDoc(doc(alice, 'groups/event-1/members/alice'), { invite: 'wrong-token' }));
  await assertSucceeds(setDoc(doc(alice, 'groups/event-1/members/alice'), { invite: token }));
  await assertSucceeds(setDoc(doc(manager, 'groups/event-1/members/manager'), { invite: token }));
  await assertSucceeds(setDoc(doc(alice, 'groups/event-1/messages/chat'), message('alice')));
  await assertFails(setDoc(doc(alice, 'groups/event-1/messages/news'), message('alice', 'announcement')));
  await assertSucceeds(setDoc(doc(manager, 'groups/event-1/messages/news'), message('manager', 'announcement')));
  await assertFails(getDoc(doc(person('bob'), 'groups/event-1/messages/chat')));
  await assertFails(setDoc(doc(alice, 'groups/event-1'), { name: 'Hijacked', enabled: true, managers: ['alice'] }));
});
test('disabling a group blocks existing members; revoked links cannot join', async () => {
  await setupGroup();
  const alice = person('alice'), admin = adminDb();
  await assertSucceeds(setDoc(doc(alice, 'groups/event-1/members/alice'), { invite: token }));
  await assertSucceeds(deleteDoc(doc(admin, `invites/${token}`)));
  await assertFails(setDoc(doc(person('bob'), 'groups/event-1/members/bob'), { invite: token }));
  await assertSucceeds(setDoc(doc(admin, 'groups/event-1'), { name: 'Event', enabled: false, managers: [] }));
  await assertFails(setDoc(doc(alice, 'groups/event-1/messages/disabled'), message('alice')));
});

test('an installed Admin with the existing key still publishes for a guest to browse', async () => {
  const visitor = env.unauthenticatedContext().firestore();
  await assertSucceeds(publish(visitor));
  await assertSucceeds(getDoc(doc(visitor, 'catalogues/main')));
  await assertFails(setDoc(doc(visitor, 'conversations/guest'), {}));
  await assertFails(getDoc(doc(visitor, 'conversations/admin/messages/hello')));
  await assertFails(setDoc(doc(visitor, 'users/admin/devices/guest'), { token: 'guest' }));
});

test('legacy profiles keep their schedule and cannot alter newly assigned roles', async () => {
  const uid = 'legacy-user';
  const email = 'legacy@example.test';
  const olderApp = env.authenticatedContext(uid, { email }).firestore();
  const ownProfile = doc(olderApp, 'users', uid);
  const legacyFields = { displayName: 'Legacy user', email, updatedAt: serverTimestamp() };
  await assertSucceeds(setDoc(ownProfile, legacyFields));
  await assertSucceeds(setDoc(doc(olderApp, 'users', uid, 'favourites', 'event-1'),
    { eventId: 'event-1', updatedAt: serverTimestamp() }));
  await assertSucceeds(setDoc(doc(olderApp, 'users', uid, 'schedule', 'session-1'),
    { eventId: 'event-1', sessionId: 'session-1', updatedAt: serverTimestamp() }));
  await assertSucceeds(setDoc(doc(adminDb(), 'users', uid), { role: 'manager' }, { merge: true }));
  await assertSucceeds(setDoc(ownProfile, legacyFields, { merge: true }));
  await assertFails(setDoc(ownProfile, legacyFields));
  await assertFails(setDoc(ownProfile, { role: 'admin' }, { merge: true }));
  assert.equal((await getDoc(ownProfile)).get('role'), 'manager');
});

test('only the assigned speaker can create an open event chat; guests must sign in to join', async () => {
  await setupGroup();
  const admin = adminDb(), speaker = person('bob'), participant = person('alice');
  const guest = env.unauthenticatedContext().firestore();
  const id = 'speaker-event';
  const docFor = db => doc(db, 'groups', id);
  const group = { name: 'Speaker event', enabled: true, managers: [], joinFromEvent: true };
  await assertFails(setDoc(docFor(speaker), group));
  await assertFails(setDoc(doc(participant, 'group_hosts', id), { speakerUid: 'alice' }));
  await assertFails(setDoc(doc(admin, 'group_hosts', id), { speakerUid: 'alice' }));
  await assertSucceeds(setDoc(doc(admin, 'group_hosts', id), { speakerUid: 'bob' }));
  await assertSucceeds(getDoc(docFor(speaker)));
  await assertFails(setDoc(docFor(participant), group));
  await assertFails(setDoc(docFor(speaker), { ...group, managers: ['bob'] }));
  await assertSucceeds(setDoc(docFor(speaker), group));
  await assertFails(setDoc(docFor(speaker), { ...group, name: 'Rewrite' }));
  await assertFails(setDoc(doc(guest, 'groups', id, 'members', 'guest'), {}));
  await assertFails(setDoc(doc(participant, 'groups/event-1/members/alice'), {}));
  await assertSucceeds(setDoc(doc(participant, 'groups', id, 'members', 'alice'), {}));
  await assertSucceeds(setDoc(doc(participant, 'groups', id, 'messages', 'hello'), message('alice')));
  await assertFails(getDoc(doc(guest, 'groups', id, 'messages', 'hello')));
  await assertSucceeds(setDoc(docFor(admin), { ...group, enabled: false }));
  await assertFails(getDoc(doc(participant, 'groups', id, 'messages', 'hello')));
});

test('the chat directory is private and can only contain genuine memberships', async () => {
  await setupGroup();
  const alice = person('alice'), bob = person('bob');
  const guest = env.unauthenticatedContext().firestore();
  const entry = db => doc(db, 'users/alice/event_chats/event-1');
  await assertFails(setDoc(entry(alice), { joinedAt: serverTimestamp() }));
  const join = writeBatch(alice);
  join.set(doc(alice, 'groups/event-1/members/alice'), { invite: token });
  join.set(entry(alice), { joinedAt: serverTimestamp() });
  await assertSucceeds(join.commit());
  await assertSucceeds(getDoc(entry(alice)));
  await assertSucceeds(getDocs(collection(alice, 'users/alice/event_chats')));
  await assertFails(getDoc(entry(bob)));
  await assertFails(getDoc(entry(guest)));
  await assertFails(setDoc(entry(alice), { joinedAt: serverTimestamp(), title: 'Tampered' }));
});
