import assert from 'node:assert/strict';
import { randomUUID } from 'node:crypto';
import './seed.mjs';

const auth = 'http://127.0.0.1:9099/identitytoolkit.googleapis.com/v1/accounts:';
const db = 'http://127.0.0.1:8080/v1/projects/demo-koskita/databases/(default)/documents/';
const account = {email: 'pemilik@example.test', password: 'KosKita123!', returnSecureToken: true};
const admin = {authorization: 'Bearer owner', 'content-type': 'application/json'};
const sign = (operation, data) => fetch(`${auth}${operation}?key=demo`, {
  method: 'POST', headers: {'content-type': 'application/json'}, body: JSON.stringify(data)
});
function request(path, token, method = 'GET', fields) {
  const headers = {'content-type': 'application/json'};
  if (token) headers.authorization = `Bearer ${token}`;
  return fetch(db + path, {method, headers, body: fields && JSON.stringify({fields})});
}
function runQuery(token, structuredQuery) {
  return fetch(db.slice(0, -1) + ':runQuery', {
    method: 'POST',
    headers: {authorization: `Bearer ${token}`, 'content-type': 'application/json'},
    body: JSON.stringify({structuredQuery}),
  });
}
async function check(res, expected) {
  const text = await res.text();
  assert.equal(res.status, expected, `HTTP ${res.status}: ${text}`);
  return text && JSON.parse(text);
}
function documentName(path) {
  return `projects/demo-koskita/databases/(default)/documents/${path}`;
}
async function commitWrites(writes, authToken = token) {
  return fetch(db.slice(0, -1) + ':commit', {
    method: 'POST',
    headers: {authorization: `Bearer ${authToken}`, 'content-type': 'application/json'},
    body: JSON.stringify({writes}),
  });
}

await check(await sign('signInWithPassword', {...account, password: 'incorrect'}), 400);
const owner = await check(await sign('signInWithPassword', account), 200);
const uid = owner.localId;
const token = owner.idToken;
const profile = await check(await request(`users/${uid}`, token), 200);
assert.equal(profile.fields.role.stringValue, 'pemilik');
await check(await request(`users/${uid}`, token, 'PATCH', {...profile.fields, role: {stringValue:'other'}}), 403);

const id = randomUUID();
const path = `residents/${id}`;
const guest = await check(await sign('signUp', {...account, email: `${id}@example.test`}), 200);
const data = {
  name: {stringValue: 'Tes'},
  email: {stringValue: guest.email},
  phone: {stringValue: '08123456789'},
  room: {integerValue: '1'},
  start: {stringValue: '2026-01-15'},
  active: {booleanValue: true},
};

function paymentFor(residentId, ownerId) {
  return {
    residentId: {stringValue: residentId},
    period: {integerValue: '0'},
    paid: {stringValue: '2026-01-18'},
    ownerId: {stringValue: ownerId},
    ownerName: {stringValue: 'Ibu Marlin'},
  };
}
function messageFor(residentId, title = 'Judul') {
  return {
    recipients: {arrayValue: {values: [{stringValue: residentId}]}},
    title: {stringValue: title},
    body: {stringValue: 'Isi'},
  };
}
async function commit(path, fields, timeField, authToken = token) {
  return fetch(db.slice(0, -1) + ':commit', {
    method: 'POST',
    headers: {authorization: `Bearer ${authToken}`, 'content-type': 'application/json'},
    body: JSON.stringify({writes: [{
      update: {name: documentName(path), fields},
      updateTransforms: [{fieldPath: timeField, setToServerValue: 'REQUEST_TIME'}],
    }]}),
  });
}

const first = `payments/${id}_0`;
const next = `payments/${id}_1`;
const reminder = `messages/${id}_reminder`;
const post = `messages/${id}_post`;
const otherId = randomUUID();
const otherPath = `residents/${otherId}`;
const otherFirst = `payments/${otherId}_0`;
const otherPost = `messages/${otherId}_post`;
const dup = await check(await sign('signUp', {...account, email: `${id}-dup@example.test`}), 200);
let otherGuest;

try {
  // Before the resident exists, nobody can read or write that record.
  await check(await request(path, null), 403);
  await check(await request(path, guest.idToken), 403);
  await check(await request(path, guest.idToken, 'PATCH', data), 403);
  await check(await request(`users/${guest.localId}`, guest.idToken, 'PATCH', profile.fields), 403);
  await check(await request(`users/${uid}`, guest.idToken), 403);

  // Owner still manages residents normally.
  await check(await request(path, token, 'PATCH', data), 200);
  data.room.integerValue = '4';
  await check(await request(path, token, 'PATCH', data), 200);
  assert.equal((await check(await request(path, token), 200)).fields.room.integerValue, '4');

  // A resident may find their own record by email, but not list everything.
  await check(await request(path, guest.idToken), 200);
  await check(await request('residents', guest.idToken), 403);
  const ownResidents = await check(await runQuery(guest.idToken, {
    from: [{collectionId: 'residents'}],
    where: {fieldFilter: {
      field: {fieldPath: 'email'},
      op: 'EQUAL',
      value: {stringValue: guest.email},
    }},
  }), 200);
  assert.equal(ownResidents.filter((row) => row.document).length, 1);
  await check(await request(path, guest.idToken, 'PATCH', data), 403);

  // Payments are owner-only until the resident account is activated.
  const payment = paymentFor(id, uid);
  await check(await commit(first, payment, 'updatedAt', guest.idToken), 403);
  await check(await commit(first, payment, 'updatedAt'), 200);
  await check(await commit(next, payment, 'updatedAt'), 403);
  await check(await request(first, guest.idToken), 403);

  // A correction may move the date but must not replace the recorder.
  const renamed = {...payment, paid: {stringValue: '2026-01-19'}, ownerName: {stringValue: 'Orang Lain'}};
  await check(await commit(first, renamed, 'updatedAt'), 403);
  const moved = {...payment, paid: {stringValue: '2026-01-20'}};
  await check(await commit(first, moved, 'updatedAt'), 200);
  const stored = await check(await request(first, token), 200);
  assert.equal(stored.fields.ownerName.stringValue, 'Ibu Marlin');
  assert.equal(stored.fields.paid.stringValue, '2026-01-20');
  const changedOwner = {...payment, ownerId: {stringValue: guest.localId}};
  await check(await commit(first, changedOwner, 'updatedAt'), 403);

  // Messages are owner-only until activation too.
  const message = messageFor(id);
  await check(await commit(reminder, {...message, billId: {stringValue: `${id}_1`}, recipientName: data.name}, 'createdAt'), 200);
  await check(await commit(post, message, 'createdAt'), 200);
  await check(await request(post, guest.idToken), 403);
  await check(await request(reminder, guest.idToken), 403);

  // Another resident and their data exist so cross-reads can be rejected.
  otherGuest = await check(await sign('signUp', {...account, email: `${otherId}@example.test`}), 200);
  const otherData = {
    name: {stringValue: 'Lain'},
    email: {stringValue: otherGuest.email},
    phone: {stringValue: '08120000001'},
    room: {integerValue: '5'},
    start: {stringValue: '2026-01-15'},
    active: {booleanValue: true},
  };
  await check(await request(otherPath, token, 'PATCH', otherData), 200);
  await check(await commit(otherFirst, paymentFor(otherId, uid), 'updatedAt'), 200);
  await check(await commit(otherPost, messageFor(otherId, 'Lain'), 'createdAt'), 200);

  // Activation links the account and the resident in one batch.
  const userFields = {
    role: {stringValue: 'penghuni'},
    name: data.name,
    phone: data.phone,
    notifications: {booleanValue: true},
    residentId: {stringValue: id},
  };
  const residentWithUser = {...data, userId: {stringValue: guest.localId}};
  await check(await commitWrites([
    {update: {name: documentName(`users/${guest.localId}`), fields: userFields}},
    {update: {name: documentName(path), fields: residentWithUser}},
  ], guest.idToken), 200);
  assert.equal((await check(await request(`users/${guest.localId}`, guest.idToken), 200)).fields.role.stringValue, 'penghuni');

  // Activated residents can read only their own records and messages.
  await check(await request(path, guest.idToken), 200);
  await check(await request(first, guest.idToken), 200);
  await check(await request(otherFirst, guest.idToken), 403);
  await check(await request(reminder, guest.idToken), 200);
  await check(await request(post, guest.idToken), 200);
  await check(await request(otherPath, guest.idToken), 403);
  await check(await request(otherPost, guest.idToken), 403);
  await check(await request('messages', guest.idToken), 403);
  await check(await request('payments', guest.idToken), 403);
  const ownMessages = await check(await runQuery(guest.idToken, {
    from: [{collectionId: 'messages'}],
    where: {fieldFilter: {
      field: {fieldPath: 'recipients'},
      op: 'ARRAY_CONTAINS',
      value: {stringValue: id},
    }},
  }), 200);
  assert.ok(ownMessages.filter((row) => row.document).length >= 2);
  const ownPayments = await check(await runQuery(guest.idToken, {
    from: [{collectionId: 'payments'}],
    where: {fieldFilter: {
      field: {fieldPath: 'residentId'},
      op: 'EQUAL',
      value: {stringValue: id},
    }},
  }), 200);
  assert.equal(ownPayments.filter((row) => row.document).length, 1);

  // Residents may change only their notification preference.
  await check(await request(`users/${guest.localId}`, guest.idToken, 'PATCH', {
    ...userFields,
    notifications: {booleanValue: false},
  }), 200);
  await check(await request(`users/${guest.localId}`, guest.idToken, 'PATCH', {
    ...userFields,
    name: {stringValue: 'Nama Lain'},
  }), 403);
  await check(await request(`users/${guest.localId}`, guest.idToken, 'PATCH', {
    ...userFields,
    role: {stringValue: 'pemilik'},
  }), 403);

  // A resident cannot write payments, messages, or resident data.
  await check(await commit(first, {...payment, paid: {stringValue: '2026-01-21'}}, 'updatedAt', guest.idToken), 403);
  await check(await commit(`messages/${id}_late`, {...message, billId: {stringValue: `${id}_1`}, recipientName: data.name}, 'createdAt', guest.idToken), 403);
  await check(await request(path, guest.idToken, 'PATCH', {...data, active: {booleanValue: false}}), 403);

  // A second account cannot claim the same resident.
  await check(await commitWrites([{
    update: {name: documentName(`users/${dup.localId}`), fields: userFields},
  }], dup.idToken), 403);
  await check(await request(path, dup.idToken, 'PATCH', {
    ...data,
    userId: {stringValue: dup.localId},
  }), 403);

  // The owner keeps the marker while editing, and cannot drop it by accident.
  await check(await request(path, token, 'PATCH', residentWithUser), 200);
  await check(await request(path, token, 'PATCH', data), 403);

  // Reminders can be resent, announcements cannot be replaced.
  await check(await commit(reminder, {...message, billId: {stringValue: `${id}_1`}, recipientName: data.name, body: {stringValue: 'Isi ulang'}}, 'createdAt'), 200);
  await check(await commit(reminder, {...message, billId: {stringValue: `${id}_1`}, recipientName: data.name, body: {stringValue: 'Isi ulang'}}, 'createdAt', guest.idToken), 403);
  await check(await commit(post, {...message, title: {stringValue: 'Ubah'}}, 'createdAt'), 403);
  await check(await commit(post, {...message, title: {stringValue: 'Ubah'}}, 'createdAt', guest.idToken), 403);
  await check(await request(post, guest.idToken, 'DELETE'), 403);
  await check(await request(first, guest.idToken, 'DELETE'), 403);

  // The resident can record period 1 only through the owner account.
  payment.period.integerValue = '1';
  payment.paid.stringValue = '2026-02-20';
  await check(await commit(next, payment, 'updatedAt'), 200);
  await check(await request(first, token, 'DELETE'), 403);
  await check(await commit(`messages/${id}_late`, {...message, billId: {stringValue: `${id}_1`}, recipientName: data.name}, 'createdAt'), 403);

  // Archiving keeps the marker but blocks payment and message reads.
  await check(await request(path, token, 'PATCH', {...residentWithUser, active: {booleanValue: false}}), 200);
  assert.equal((await check(await request(path, token), 200)).fields.userId.stringValue, guest.localId);
  await check(await request(path, guest.idToken), 200);
  await check(await request(first, guest.idToken), 403);
  await check(await request(reminder, guest.idToken), 403);
  await check(await request(first, token), 200);

  console.log('OK: login, hak akses, penghuni, pembayaran, pengingat, pengumuman, dan arsip.');
} finally {
  for (const doc of [first, next, reminder, post, `messages/${id}_late`, otherFirst, otherPost]) {
    await request(doc, 'owner', 'DELETE');
  }
  await request(path, 'owner', 'DELETE');
  await request(otherPath, 'owner', 'DELETE');
  await request(`users/${guest.localId}`, 'owner', 'DELETE');
  if (otherGuest) {
    await request(`users/${otherGuest.localId}`, 'owner', 'DELETE');
    await sign('delete', {idToken: otherGuest.idToken});
  }
  await request(`users/${dup.localId}`, 'owner', 'DELETE');
  await sign('delete', {idToken: guest.idToken});
  await sign('delete', {idToken: dup.idToken});
}
