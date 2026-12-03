import {pathToFileURL} from 'node:url';
import {initializeApp, deleteApp} from 'firebase/app';
import {
  connectAuthEmulator, createUserWithEmailAndPassword, getAuth,
  signInWithEmailAndPassword,
} from 'firebase/auth';
import {
  connectFirestoreEmulator, doc, getDoc, getDocFromServer, getFirestore, serverTimestamp,
  setDoc, updateDoc, writeBatch,
} from 'firebase/firestore';
import {initializeTestEnvironment} from '@firebase/rules-unit-testing';

export const projectId = 'demo-eventa';
export const eventId = 'demo-tech-day';
export const closedEventId = 'demo-design-night';
export const invite = 'a'.repeat(64);
export const demoPassword = 'EventaDemoOnly2026!';
const people = [
  ['admin', 'Demo Admin'],
  ['participant', 'Linh Nguyen'],
  ['speaker', 'Minh Tran'],
  ['manager', 'An Pham'],
  ['guest', 'Vy Le'],
];

function localEndpoint(variable, port) {
  const value = process.env[variable];
  if (value !== `127.0.0.1:${port}` && value !== `localhost:${port}`) {
    throw new Error(`Run inside the local demo-eventa emulators; expected ${variable} on port ${port}.`);
  }
}

export function requireLocalEmulators() {
  localEndpoint('FIREBASE_AUTH_EMULATOR_HOST', 9099);
  localEndpoint('FIRESTORE_EMULATOR_HOST', 8086);
  if (process.env.GCLOUD_PROJECT && process.env.GCLOUD_PROJECT !== projectId) {
    throw new Error('Refusing to seed a non-demo project.');
  }
}

export function connect(name) {
  requireLocalEmulators();
  const app = initializeApp({apiKey: 'fake-demo-key', projectId}, name);
  const auth = getAuth(app);
  connectAuthEmulator(auth, 'http://127.0.0.1:9099', {disableWarnings: true});
  const db = getFirestore(app);
  connectFirestoreEmulator(db, '127.0.0.1', 8086);
  return {app, auth, db};
}

export function demoEmail(role) {
  return `${role}@eventa.test`;
}

function day(offset) {
  const date = new Date();
  date.setUTCDate(date.getUTCDate() + offset);
  return date.toISOString().slice(0, 10);
}

function event(id, name, date, categoryCode, sessions) {
  return {
    id, name, date, categoryCode, sessions,
    description: 'Sample only. This is not a real event.',
    location: 'Demo campus', organiser: 'Eventa demo', type: 'Workshop',
    status: 'Upcoming', image: '', createdAt: Date.now(),
  };
}

function session(id, name, time, endTime) {
  return {id, name, time, endTime, room: 'Lab 1', speaker: 'Minh Tran', type: 'Workshop'};
}

export async function seedDemo({populateExampleActivity = true} = {}) {
  requireLocalEmulators();
  const env = await initializeTestEnvironment({
    projectId, firestore: {host: '127.0.0.1', port: 8086},
  });
  const clients = {};
  const opened = [];
  const writeKey = '1'.repeat(64);
  try {
    for (const [role, name] of people) {
      const client = connect(`seed-${role}`);
      opened.push(client.app);
      clients[role] = client;
      const email = demoEmail(role);
      let user;
      try {
        ({user} = await createUserWithEmailAndPassword(client.auth, email, demoPassword));
      } catch (error) {
        if (error.code !== 'auth/email-already-in-use') throw error;
        ({user} = await signInWithEmailAndPassword(client.auth, email, demoPassword));
      }
      client.uid = user.uid;
      if (role !== 'admin') {
        const profile = doc(client.db, 'users', user.uid);
        if (!(await getDoc(profile)).exists()) {
          await setDoc(profile, {name, role: 'participant'});
        }
      }
    }

    const admin = clients.admin.db;
    await env.withSecurityRulesDisabled(async context => {
      const system = context.firestore();
      await setDoc(doc(system, 'users', clients.admin.uid), {name: 'Demo Admin', role: 'admin'});
      await setDoc(doc(system, 'sync_config/publisher'), {writeKey});
    });
    for (const role of ['speaker', 'manager']) {
      const target = doc(admin, 'users', clients[role].uid);
      const profile = await getDocFromServer(target);
      if (!profile.exists()) throw new Error(`Missing seeded ${role} profile.`);
      await updateDoc(target, {role});

    }

    const catalogue = doc(admin, 'catalogues/main');
    const current = (await getDoc(catalogue)).data();
    const sourceId = current?.sourceId ?? '5332bec0-f603-4822-9df0-823c68136d63';
    const revision = (current?.revision ?? 0) + 1;
    const batch = writeBatch(admin);
    batch.set(doc(admin, 'sync_writes/current'), {writeKey, sourceId, revision, updatedAt: serverTimestamp()});
    batch.set(catalogue, {
      schemaVersion: 1, sourceId, revision, updatedAt: serverTimestamp(),
      events: [
        event(eventId, 'Demo Tech Day', day(7), 'Technology', [
          session('demo-opening', 'Opening keynote', '09:00', '10:00'),
          session('demo-workshop', 'Build your first app', '09:30', '11:00'),
        ]),
        event(closedEventId, 'Demo Design Night', day(14), 'Design', [
          session('demo-design', 'Design review', '18:00', '19:00'),
        ]),
      ],
    });
    await batch.commit();
    await setDoc(doc(admin, 'groups', eventId), {
      name: 'Demo Tech Day group', enabled: true, managers: [clients.manager.uid],
    });
    await setDoc(doc(admin, 'groups', closedEventId), {
      name: 'Demo Design Night group', enabled: false, managers: [],
    });
    const inviteDoc = doc(admin, 'invites', invite);
    if (!(await getDoc(inviteDoc)).exists()) await setDoc(inviteDoc, {groupId: eventId});
    await setDoc(doc(admin, 'waitlists', eventId), {open: true});
    await setDoc(doc(admin, 'waitlists', closedEventId), {open: false});

    const participant = clients.participant;
    const conversation = doc(participant.db, 'conversations', participant.uid);
    if (!(await getDoc(conversation)).exists()) await setDoc(conversation, {});
    const greeting = doc(participant.db, 'conversations', participant.uid, 'messages', 'demo-greeting');
    if (!(await getDoc(greeting)).exists()) {
      await setDoc(greeting, {senderId: participant.uid, text: 'Where is Lab 1?',
        kind: 'message', sentAt: serverTimestamp()});
      await setDoc(doc(admin, 'conversations', participant.uid, 'messages', 'demo-reply'),
        {senderId: clients.admin.uid, text: 'On the first floor of the demo campus.',
          kind: 'message', sentAt: serverTimestamp()});
    }

    if (populateExampleActivity) {
      const manager = clients.manager;
      const membership = doc(manager.db, 'groups', eventId, 'members', manager.uid);
      try {
        if (!(await getDoc(membership)).exists()) await setDoc(membership, {invite});
      } catch (error) {
        if (error.code !== 'permission-denied') throw error;
        await setDoc(membership, {invite});
      }
      const announcement = doc(manager.db, 'groups', eventId, 'messages', 'demo-announcement');
      if (!(await getDoc(announcement)).exists()) {
        await setDoc(announcement, {senderId: manager.uid, text: 'Welcome! Bring a laptop to the workshop.',
          kind: 'announcement', sentAt: serverTimestamp()});
      }
      const guest = clients.guest;
      const waiting = doc(guest.db, 'waitlists', eventId, 'entries', guest.uid);
      if (!(await getDoc(waiting)).exists()) {
        await setDoc(waiting, {name: 'Vy Le', status: 'waiting', queuedAt: serverTimestamp()});
      }
    }

    return Object.fromEntries(Object.entries(clients).map(([role, client]) => [role, client.uid]));
  } finally {
    await Promise.all(opened.map(app => deleteApp(app)));
    await env.cleanup();
  }
}

if (process.argv[1] && import.meta.url === pathToFileURL(process.argv[1]).href) {
  await seedDemo();
  console.log('Ready: Demo Tech Day and Demo Design Night (emulator only).');
  console.log(`Accounts: admin/participant/speaker/manager/guest @eventa.test. Demo password: ${demoPassword}`);
  console.log(`Invitation: eventa://event/${eventId}?invite=${invite}`);
}
