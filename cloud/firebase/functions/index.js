const { onDocumentCreated } = require('firebase-functions/v2/firestore');
const { initializeApp } = require('firebase-admin/app');
const { getFirestore } = require('firebase-admin/firestore');
const { getMessaging } = require('firebase-admin/messaging');
initializeApp();
const db = getFirestore();

async function notifyUsers(userIds, messageId, title) {
  const devices = [];
  for (const uid of new Set(userIds)) {
    const rows = await db.collection(`users/${uid}/devices`).get();
    for (const row of rows.docs) if (typeof row.get('token') === 'string') devices.push(row);
  }
  for (let i = 0; i < devices.length; i += 500) {
    const batch = devices.slice(i, i + 500);
    const result = await getMessaging().sendEachForMulticast({
      tokens: batch.map(row => row.get('token')),
      // Keep private message text off the lock screen, including during account switching.
      notification: { title, body: 'Open Eventa to read your new message.' },
      android: { notification: { channelId: 'eventa_messages', tag: messageId } },
    });
    await Promise.all(result.responses.map((response, index) => {
      if (['messaging/registration-token-not-registered', 'messaging/invalid-registration-token'].includes(response.error?.code)) return batch[index].ref.delete();
      return undefined;
    }));
  }
}
exports.privateMessage = onDocumentCreated({ document: 'conversations/{uid}/messages/{messageId}', region: 'asia-southeast1' }, async event => {
  const sender = event.data.get('senderId');
  if (sender === event.params.uid) {
    const admins = await db.collection('users').where('role', '==', 'admin').get();
    await notifyUsers(admins.docs.map(row => row.id), event.params.messageId, 'New private message');
  } else {
    await notifyUsers([event.params.uid], event.params.messageId, 'Admin replied');
  }
});
exports.groupMessage = onDocumentCreated({ document: 'groups/{gid}/messages/{messageId}', region: 'asia-southeast1' }, async event => {
  const group = await db.doc(`groups/${event.params.gid}`).get();
  if (group.get('enabled') !== true) return;
  const members = await group.ref.collection('members').get();
  const admins = await db.collection('users').where('role', '==', 'admin').get();
  const recipients = [...members.docs, ...admins.docs].map(row => row.id).filter(uid => uid !== event.data.get('senderId'));
  await notifyUsers(recipients, event.params.messageId, event.data.get('kind') === 'announcement' ? 'Event announcement' : 'New event group message');
});
