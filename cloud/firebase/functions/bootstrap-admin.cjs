// Run only on a trusted machine using Application Default Credentials, never inside an app.
const { initializeApp, applicationDefault } = require('firebase-admin/app');
const { getAuth } = require('firebase-admin/auth');
const { getFirestore } = require('firebase-admin/firestore');
const uid = process.argv[2];
if (!uid || uid.includes('/')) throw new Error('Usage: node bootstrap-admin.cjs FIREBASE_AUTH_UID');
initializeApp({ credential: applicationDefault() });
(async () => {
  const user = await getAuth().getUser(uid);
  await getFirestore().doc(`users/${uid}`).set({ name: user.displayName || 'Admin', role: 'admin' });
  console.log('Admin profile assigned to the specified existing Auth account.');
})().catch(error => { console.error(error.code || 'Admin setup failed'); process.exitCode = 1; });
