// Local-only test account. Never send emulator credentials to a real project.
const auth = 'http://127.0.0.1:9099/identitytoolkit.googleapis.com/v1/accounts:';
const db = 'http://127.0.0.1:8080/v1/projects/demo-koskita/databases/(default)/documents';
const account = {email: 'pemilik@example.test', password: 'KosKita123!', returnSecureToken: true};
const admin = {authorization: 'Bearer owner', 'content-type': 'application/json'};
const response = await fetch(auth + 'signUp?key=demo', {
  method: 'POST', headers: {'content-type': 'application/json'}, body: JSON.stringify(account)
});
let user = await response.json();
if (user.error?.message === 'EMAIL_EXISTS') {
  const lookup = await fetch(auth + 'lookup?key=demo', {
    method: 'POST', headers: admin, body: JSON.stringify({email: [account.email]})
  });
  user = (await lookup.json()).users?.[0];
}
if (!user?.localId) throw new Error('Akun uji tidak tersedia. Periksa emulator Auth.');
const path = `${db}/users/${user.localId}`;
const existing = await fetch(path, {headers: admin});
if (existing.status === 404) {
  const created = await fetch(path + '?currentDocument.exists=false', {
    method: 'PATCH', headers: admin,
    body: JSON.stringify({fields: {
      role: {stringValue: 'pemilik'}, name: {stringValue: 'Ibu Marlin'},
      phone: {stringValue: '0811-7000-1234'}, notifications: {booleanValue: true}
    }})
  });
  if (!created.ok) throw new Error(await created.text());
} else if (!existing.ok) {
  throw new Error(await existing.text());
}
console.log('Profil uji siap: ' + account.email);

if (process.argv.includes('--examples')) {
  const now = new Date();
  const date = (offset, day) => new Date(Date.UTC(now.getFullYear(),now.getMonth()+offset,day)).toISOString().slice(0,10);
  async function add(path, fields) {
    const result = await fetch(`${db}/${path}?currentDocument.exists=false`, {
      method:'PATCH', headers:admin, body:JSON.stringify({fields})
    });
    if (!result.ok && result.status !== 409) throw new Error(await result.text());
  }
  // Older exports lack ownerName; fill only that field without touching dates.
  async function backfillOwner(path) {
    const current = await fetch(`${db}/${path}`, {headers: admin});
    if (!current.ok) return;
    const fields = (await current.json()).fields ?? {};
    if (fields.ownerName?.stringValue) return;
    const result = await fetch(`${db}/${path}?updateMask.fieldPaths=ownerName`, {
      method:'PATCH', headers:admin,
      body:JSON.stringify({fields:{ownerName:{stringValue:'Ibu Marlin'}}})
    });
    if (!result.ok) throw new Error(await result.text());
  }
  for (const [room, name, day, paid] of [
    [1, 'Rizky Pratama', 5, true],
    [2, 'Siti Nurhaliza', 23, false],
    [3, 'Dimas Anggara', 8, false],
    [4, 'Putri Maharani', 12, true],
  ]) {
    const id = `contoh-${room}`;
    await add(`residents/${id}`, {
      name:{stringValue:name},email:{stringValue:`${id}@example.test`},room:{integerValue:String(room)},
      phone:{stringValue:`08000000000${room}`},start:{stringValue:date(-1,day)},active:{booleanValue:true}
    });
    for (const period of paid ? [0,1] : [0]) {
      const paymentPath = `payments/${id}_${period}`;
      await add(paymentPath,{
        residentId:{stringValue:id},period:{integerValue:String(period)},
        paid:{stringValue:date(period-1,period ? Math.min(day,now.getDate()) : day)},
        ownerId:{stringValue:user.localId},ownerName:{stringValue:'Ibu Marlin'},
        updatedAt:{timestampValue:now.toISOString()}
      });
      await backfillOwner(paymentPath);
    }
  }
  console.log('Empat penghuni contoh tersedia di emulator.');
}
