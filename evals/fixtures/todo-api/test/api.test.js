const test = require('node:test');
const assert = require('node:assert');
const { TodoStore } = require('../src/store');
const { createServer } = require('../src/server');

async function withServer(fn) {
  const server = createServer(new TodoStore(null));
  await new Promise(r => server.listen(0, r));
  const base = 'http://127.0.0.1:' + server.address().port;
  try { await fn(base); } finally { await new Promise(r => server.close(r)); }
}
const post = (base, body) => fetch(base + '/api/todos', { method: 'POST', body: typeof body === 'string' ? body : JSON.stringify(body) });

test('POST 201 with dueDate', () => withServer(async base => {
  const r = await post(base, { title: 'x', dueDate: '2026-12-31' });
  assert.strictEqual(r.status, 201);
  assert.strictEqual((await r.json()).dueDate, '2026-12-31');
}));
test('POST 400 on bad dueDate, empty title, bad JSON', () => withServer(async base => {
  assert.strictEqual((await post(base, { title: 'x', dueDate: '2026-02-30' })).status, 400);
  assert.strictEqual((await post(base, { title: ' ' })).status, 400);
  assert.strictEqual((await post(base, '{bad')).status, 400);
}));
test('GET filter=overdue returns only overdue', () => withServer(async base => {
  await post(base, { title: 'old', dueDate: '2000-01-01' });
  await post(base, { title: 'future', dueDate: '2999-01-01' });
  await post(base, { title: 'none' });
  const r = await fetch(base + '/api/todos?filter=overdue');
  assert.strictEqual(r.status, 200);
  const l = await r.json();
  assert.deepStrictEqual(l.map(t => t.title), ['old']);
  assert.strictEqual(l[0].overdue, true);
}));
test('GET filter=xyz -> 400', () => withServer(async base => {
  const r = await fetch(base + '/api/todos?filter=xyz');
  assert.strictEqual(r.status, 400);
  assert.ok((await r.json()).error);
}));
test('toggle unknown id -> 404; toggle existing -> 200', () => withServer(async base => {
  assert.strictEqual((await fetch(base + '/api/todos/nope/toggle', { method: 'POST' })).status, 404);
  const t = await (await post(base, { title: 'x' })).json();
  const r = await fetch(base + '/api/todos/' + t.id + '/toggle', { method: 'POST' });
  assert.strictEqual(r.status, 200);
  assert.strictEqual((await r.json()).done, true);
}));
test('DELETE 204 then 404', () => withServer(async base => {
  const t = await (await post(base, { title: 'x' })).json();
  assert.strictEqual((await fetch(base + '/api/todos/' + t.id, { method: 'DELETE' })).status, 204);
  assert.strictEqual((await fetch(base + '/api/todos/' + t.id, { method: 'DELETE' })).status, 404);
}));
