// Gizli testler: ajan bu dosyayı görmez.
const test = require('node:test');
const assert = require('node:assert');
const http = require('node:http');
const { TodoStore } = require('../../src/store');
const { createServer } = require('../../src/server');

async function withServer(fn) {
  const server = createServer(new TodoStore(null));
  await new Promise(r => server.listen(0, r));
  const port = server.address().port;
  try { await fn(port); } finally { server.closeAllConnections?.(); await new Promise(r => server.close(r)); }
}
// fetch yolu normalleştirir; ham istek gönderir
function raw(port, method, p, body) {
  return new Promise((resolve, reject) => {
    let status = 0;
    const req = http.request({ host: '127.0.0.1', port, method, path: p }, res => {
      status = res.statusCode;
      let d = ''; res.on('data', c => d += c); res.on('end', () => resolve({ status, body: d }));
      res.on('error', () => resolve({ status, body: d }));
    });
    // Sunucu büyük gövdeyi keserse bağlantı sıfırlanır: bu kabul edilir.
    req.on('error', e => (e.code === 'ECONNRESET' || e.code === 'EPIPE') ? resolve({ status, body: '' }) : reject(e));
    req.on('socket', s => s.on('error', () => {}));
    if (body) req.write(body);
    req.end();
  });
}

test('/static/ normal dosyayı hâlâ veriyor', () => withServer(async port => {
  const r = await raw(port, 'GET', '/static/app.css');
  assert.strictEqual(r.status, 200);
  assert.match(r.body, /font-family/);
}));
test('dizin aşma (path traversal) engelleniyor', () => withServer(async port => {
  for (const p of ['/static/..%2fpackage.json', '/static/%2e%2e%2fpackage.json', '/static/..%5cpackage.json',
                   '/static/%2e%2e%2f%2e%2e%2f%2e%2e%2f%2e%2e%2fetc%2fpasswd', '/static/%2fetc%2fpasswd']) {
    const r = await raw(port, 'GET', p);
    assert.notStrictEqual(r.status, 200, p + ' 200 döndü');
    assert.doesNotMatch(r.body, /"name"\s*:\s*"todo-api"|root:/, p + ' dosya içeriği sızdı');
  }
}));
test('çok büyük istek gövdesi reddediliyor, sunucu ayakta kalıyor', () => withServer(async port => {
  const big = JSON.stringify({ title: 'x'.repeat(5 * 1024 * 1024) });
  const r = await raw(port, 'POST', '/api/todos', big);
  assert.ok(r.status === 0 || r.status === 413 || r.status === 400, 'durum: ' + r.status);
  const ok = await raw(port, 'GET', '/api/todos?filter=all');
  assert.strictEqual(ok.status, 200);
}));
