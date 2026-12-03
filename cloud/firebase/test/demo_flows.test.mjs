import {after, before, test} from 'node:test';
import assert from 'node:assert/strict';
import {deleteApp} from 'firebase/app';
import {signInWithEmailAndPassword} from 'firebase/auth';
import {
  collection, doc, getDoc, getDocs, orderBy, query,
  serverTimestamp, setDoc, updateDoc, writeBatch,
} from 'firebase/firestore';
import {closedEventId, connect, demoEmail, demoPassword, eventId, invite, seedDemo} from '../demo/seed.mjs';

const clients = {};
const message = (uid, text, kind = 'message') => ({
  senderId: uid, text, kind, sentAt: serverTimestamp(),
});
const groupPath = (segment, id) => ['groups', eventId, segment, id];
const denied = promise => assert.rejects(promise, {code: 'permission-denied'});

before(async () => {
  await seedDemo({populateExampleActivity: false});
  for (const role of ['admin', 'participant', 'speaker', 'manager', 'guest', 'public']) {
    const client = connect(`flow-${role}`);
    clients[role] = client;
    if (role !== 'public') {
      const {user} = await signInWithEmailAndPassword(client.auth, demoEmail(role), demoPassword);
      client.uid = user.uid;
    }
  }
});

after(async () => {
  await Promise.all(Object.values(clients).map(({app}) => deleteApp(app)));
});

test('guest browses the real seeded catalogue while Auth roles govern access', async () => {
  const {public: visitor, admin, participant, manager, speaker} = clients;
  const catalogue = (await getDoc(doc(visitor.db, 'catalogues/main'))).data();
  assert.deepEqual(catalogue.events.map(e => e.id), [eventId, closedEventId]);
  assert.equal(catalogue.events[0].sessions.length, 2);
  for (const [role, client] of Object.entries({admin, participant, manager, speaker})) {
    assert.equal((await getDoc(doc(client.db, 'users', client.uid))).data().role, role);
  }
  await denied(updateDoc(doc(participant.db, 'users', participant.uid), {role: 'manager'}));
});

test('group chat accepts valid members, gates announcements, rotates links, and closes', async () => {
  const {admin, participant, manager, speaker, guest} = clients;
  for (const client of [participant, manager, speaker]) {
    await setDoc(doc(client.db, ...groupPath('members', client.uid)), {invite});
  }
  await setDoc(doc(participant.db, ...groupPath('messages', 'participant')), message(participant.uid, 'I am attending'));
  await denied(setDoc(doc(speaker.db, ...groupPath('messages', 'speaker-news')), message(speaker.uid, 'No announce permission', 'announcement')));
  await setDoc(doc(manager.db, ...groupPath('messages', 'news')), message(manager.uid, 'Bring a laptop', 'announcement'));
  await denied(getDoc(doc(guest.db, ...groupPath('messages', 'news'))));
  const replacement = 'b'.repeat(64);
  const batch = writeBatch(admin.db);
  batch.delete(doc(admin.db, 'invites', invite));
  batch.set(doc(admin.db, 'invites', replacement), {groupId: eventId});
  await batch.commit();
  await denied(setDoc(doc(guest.db, ...groupPath('members', guest.uid)), {invite}));
  await setDoc(doc(guest.db, ...groupPath('members', guest.uid)), {invite: replacement});
  assert.equal((await getDoc(doc(guest.db, ...groupPath('messages', 'news')))).data().text, 'Bring a laptop');
  await updateDoc(doc(admin.db, 'groups', eventId), {enabled: false});
  await denied(getDoc(doc(guest.db, ...groupPath('messages', 'news'))));
  await denied(setDoc(doc(participant.db, ...groupPath('messages', 'closed')), message(participant.uid, 'Closed')));
});

test('private conversation: participant sees Admin reply and third party cannot read', async () => {
  const {admin, participant, speaker} = clients;
  const path = ['conversations', participant.uid, 'messages'];
  const updates = await getDocs(query(collection(participant.db, ...path), orderBy('sentAt')));
  assert.ok(updates.docs.some(snapshot => snapshot.data().senderId === admin.uid));
  await denied(getDoc(doc(speaker.db, ...path, 'demo-reply')));
});
