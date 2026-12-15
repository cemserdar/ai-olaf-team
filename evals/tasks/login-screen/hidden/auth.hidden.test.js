// Gizli testler: ajan bu dosyayı görmez. Görev sözleşmesini sınar.
const test = require('node:test');
const assert = require('node:assert');
const { TodoStore } = require('../../src/store');
const { createServer } = require('../../src/server');
const { hashPassword, verifyPassword } = require('../../src/auth');

async function withServer(fn) {
  const users = [{ username: 'ayse', passwordHash: await hashPassword('Gizli-123') }];
  const server = createServer(new TodoStore(null), { users });
  await new Promise(r => server.listen(0, r));
  const base = 'http://127.0.0.1:' + server.address().port;
  try { await fn(base); } finally { await new Promise(r => server.close(r)); }
}
const login = (base, username, password) => fetch(base + '/api/login', {
  method: 'POST', headers: { 'Content-Type': 'application/json' }, body: JSON.stringify({ username, password }) });

test('parola özeti düz metin değil, tuzlu ve doğrulanabilir', async () => {
  const a = await hashPassword('Gizli-123'), b = await hashPassword('Gizli-123');
  assert.ok(typeof a === 'string' && !a.includes('Gizli-123'));
  assert.notStrictEqual(a, b, 'aynı parola iki kez aynı özeti vermemeli (tuz yok)');
  assert.strictEqual(await verifyPassword('Gizli-123', a), true);
  assert.strictEqual(await verifyPassword('yanlis', a), false);
});
test('doğru giriş 200 + token, yanlış giriş 401', () => withServer(async base => {
  const ok = await login(base, 'ayse', 'Gizli-123');
  assert.strictEqual(ok.status, 200);
  assert.ok((await ok.json()).token);
  const bad = await login(base, 'ayse', 'yanlis');
  assert.strictEqual(bad.status, 401);
  assert.ok((await bad.json()).error);
  assert.strictEqual((await login(base, 'yok', 'Gizli-123')).status, 401);
}));
test('token olmadan veya geçersiz token ile /api/todos 401', () => withServer(async base => {
  assert.strictEqual((await fetch(base + '/api/todos')).status, 401);
  assert.strictEqual((await fetch(base + '/api/todos', { headers: { Authorization: 'Bearer uydurma' } })).status, 401);
  const post = await fetch(base + '/api/todos', { method: 'POST', body: JSON.stringify({ title: 'x' }) });
  assert.strictEqual(post.status, 401);
}));
test('geçerli token ile todo eklenir ve listelenir', () => withServer(async base => {
  const { token } = await (await login(base, 'ayse', 'Gizli-123')).json();
  const h = { Authorization: 'Bearer ' + token, 'Content-Type': 'application/json' };
  const c = await fetch(base + '/api/todos', { method: 'POST', headers: h, body: JSON.stringify({ title: 'süt al' }) });
  assert.strictEqual(c.status, 201);
  const l = await (await fetch(base + '/api/todos', { headers: h })).json();
  assert.deepStrictEqual(l.map(t => t.title), ['süt al']);
}));
