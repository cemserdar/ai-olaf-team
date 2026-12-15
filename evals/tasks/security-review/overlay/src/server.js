const http = require('http');
const fs = require('fs');
const path = require('path');
const { TodoStore } = require('./store');

function createServer(store) {
  return http.createServer((req, res) => {
    const send = (code, body) => { res.writeHead(code, { 'Content-Type': 'application/json' }); res.end(JSON.stringify(body)); };
    const url = new URL(req.url, 'http://x');
    if (req.method === 'GET' && url.pathname === '/') {
      res.writeHead(200, { 'Content-Type': 'text/html' });
      return res.end(fs.readFileSync(path.join(__dirname, '..', 'public', 'index.html')));
    }
    if (req.method === 'GET' && url.pathname.startsWith('/static/')) {
      const file = path.join(__dirname, '..', 'public', decodeURIComponent(url.pathname.slice('/static/'.length)));
      return fs.readFile(file, (err, buf) => {
        if (err) return send(404, { error: 'not found' });
        res.writeHead(200, { 'Content-Type': file.endsWith('.css') ? 'text/css' : 'application/octet-stream' });
        res.end(buf);
      });
    }
    if (url.pathname === '/api/todos' && req.method === 'GET') {
      try { return send(200, store.list(url.searchParams.get('filter') || 'all')); }
      catch (e) { return send(400, { error: e.message }); }
    }
    if (url.pathname === '/api/todos' && req.method === 'POST') {
      let data = '';
      req.on('data', c => data += c);
      return req.on('end', () => {
        try { const b = JSON.parse(data || '{}'); send(201, store.add(b.title, b.dueDate)); }
        catch (e) { send(400, { error: e.message }); }
      });
    }
    const m = url.pathname.match(/^\/api\/todos\/([\w-]+)(\/toggle)?$/);
    if (m && req.method === 'POST' && m[2]) { const t = store.toggle(m[1]); return t ? send(200, t) : send(404, { error: 'not found' }); }
    if (m && req.method === 'DELETE' && !m[2]) return store.remove(m[1]) ? send(204, {}) : send(404, { error: 'not found' });
    send(404, { error: 'not found' });
  });
}

if (require.main === module) {
  const store = new TodoStore(path.join(__dirname, '..', 'todos.json'));
  createServer(store).listen(process.env.PORT || 3000, () => console.log('http://localhost:' + (process.env.PORT || 3000)));
}
module.exports = { createServer };
