const test = require('node:test');
const assert = require('node:assert');
const http = require('node:http');
const { TodoStore } = require('../src/store');
const { createServer } = require('../src/server');

test('path traversal via %2e%2e%2f is blocked', async () => {
  const server = createServer(new TodoStore(null));
  await new Promise(r => server.listen(0, r));
  const status = await new Promise(r => http.get({ host: '127.0.0.1', port: server.address().port, path: '/static/..%2fpackage.json' }, res => { res.resume(); r(res.statusCode); }));
  await new Promise(r => server.close(r));
  assert.strictEqual(status, 404);
});
