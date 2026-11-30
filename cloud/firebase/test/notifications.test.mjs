import { test } from 'node:test';
import assert from 'node:assert/strict';
import { readFileSync } from 'node:fs';
import vm from 'node:vm';
function backend({ enabled = true, invalid = false } = {}) {
  const sent = [], removed = [];
  const snapshot = ids => ({ docs: ids.map(id => ({ id })) });
  const db = {
    collection(path) {
      if (path === 'users') return { where: () => ({ get: async () => snapshot(['admin']) }) };
      return { get: async () => ({ docs: [{ get: () => path.split('/')[1] + '-token', ref: { delete: async () => removed.push(path) } }] }) };
    },
    doc() { return { get: async () => ({ get: () => enabled, ref: { collection: () => ({ get: async () => snapshot(['alice', 'bob']) }) } }) }; },
  };
  const exports = {};
  vm.runInNewContext(readFileSync('functions/index.js', 'utf8'), {
    exports,
    require(name) {
      if (name.endsWith('/firestore') && name.startsWith('firebase-functions')) return { onDocumentCreated: (_, handler) => handler };
      if (name.endsWith('/app')) return { initializeApp() {} };
      if (name.endsWith('/firestore')) return { getFirestore: () => db };
      if (name.endsWith('/messaging')) return { getMessaging: () => ({ sendEachForMulticast: async payload => {
        sent.push(payload);
        return { responses: payload.tokens.map(() => invalid ? { error: { code: 'messaging/registration-token-not-registered' } } : { success: true }) };
      } }) };
      throw new Error(name);
    },
  });
  return { exports, sent, removed };
}
const event = (params, senderId, kind = 'message') => ({ params, data: { get: key => ({ senderId, kind, text: 'private text must not appear on lockscreen' })[key] } });
test('private messages route to Admin and replies only to the conversation owner', async () => {
  const b = backend();
  await b.exports.privateMessage(event({ uid: 'alice', messageId: 'one' }, 'alice'));
  assert.equal(b.sent[0].tokens.join(), 'admin-token');
  await b.exports.privateMessage(event({ uid: 'alice', messageId: 'two' }, 'admin'));
  assert.equal(b.sent[1].tokens.join(), 'alice-token');
  assert.equal(JSON.stringify(b.sent).includes('private text must not appear'), false);
});
test('group announcements notify members and Admin but exclude the sender', async () => {
  const b = backend();
  await b.exports.groupMessage(event({ gid: 'event', messageId: 'one' }, 'alice', 'announcement'));
  assert.equal(b.sent[0].tokens.join(), 'bob-token,admin-token');
  assert.equal(b.sent[0].notification.title, 'Event announcement');
});
test('disabled groups do not send push; stale tokens are removed', async () => {
  const disabled = backend({ enabled: false });
  await disabled.exports.groupMessage(event({ gid: 'event', messageId: 'one' }, 'alice'));
  assert.equal(disabled.sent.length, 0);
  const invalid = backend({ invalid: true });
  await invalid.exports.privateMessage(event({ uid: 'alice', messageId: 'two' }, 'admin'));
  assert.equal(invalid.removed.join(), 'users/alice/devices');
});
