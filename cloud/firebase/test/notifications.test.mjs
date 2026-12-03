import { test } from 'node:test';
import assert from 'node:assert/strict';
import { isDeepStrictEqual } from 'node:util';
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
      if (name.endsWith('/firestore') && name.startsWith('firebase-functions')) return { onDocumentCreated: (_, handler) => handler, onDocumentWritten: (_, handler) => handler };
      if (name === 'node:util') return { isDeepStrictEqual };
      if (name.endsWith('/app')) return { initializeApp() {} };
      if (name.endsWith('/firestore')) return { getFirestore: () => db };
      if (name.endsWith('/messaging')) return { getMessaging: () => ({ send: async payload => sent.push(payload), sendEachForMulticast: async payload => {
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
  assert.equal(b.sent[1].data.type, 'messages');
  assert.equal(JSON.stringify(b.sent).includes('private text must not appear'), false);
});
test('group announcements notify members and Admin but exclude the sender', async () => {
  const b = backend();
  await b.exports.groupMessage(event({ gid: 'event', messageId: 'one' }, 'alice', 'announcement'));
  assert.equal(b.sent[0].tokens.join(), 'bob-token,admin-token');
  assert.equal(b.sent[0].notification.title, 'Event announcement');
  assert.equal(b.sent[0].data.eventId, 'event');
  assert.equal(b.sent[0].topic, undefined);
});
test('disabled groups do not send push; stale tokens are removed', async () => {
  const disabled = backend({ enabled: false });
  await disabled.exports.groupMessage(event({ gid: 'event', messageId: 'one' }, 'alice'));
  assert.equal(disabled.sent.length, 0);
  const invalid = backend({ invalid: true });
  await invalid.exports.privateMessage(event({ uid: 'alice', messageId: 'two' }, 'admin'));
  assert.equal(invalid.removed.join(), 'users/alice/devices');
});

test('public catalogue changes use the guest topic, while a repeated snapshot stays quiet', async () => {
  const b = backend();
  const before = { get: () => [{ id: 'first', name: 'First event' }] };
  await b.exports.publicEvents({ data: { before, after: before } });
  assert.equal(b.sent.length, 0);
  const after = { get: () => [{ id: 'first', name: 'Updated event name' }] };
  await b.exports.publicEvents({ data: { before, after } });
  assert.equal(b.sent.length, 1);
  assert.equal(b.sent[0].topic, 'eventa_public_events');
  assert.equal(b.sent[0].data.type, 'events');
  assert.equal(b.sent[0].tokens, undefined);
});
