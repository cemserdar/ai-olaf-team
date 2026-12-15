const http = require('http');
const fs = require('fs');
const path = require('path');
const { TodoStore } = require('./store');
const { verifyPassword, Sessions } = require('./auth');

function createServer(store, options = {}) {
  const users = options.users || [];
  const sessions = new Sessions();
  const readBody = (req, cb) => { let d = ''; req.on('data', c => d += c); req.on('end', () => cb(d)); };
  return http.createServer((req, res) => {
    const send = (code, body) => { res.writeHead(code, { 'Content-Type': 'application/json' }); res.end(JSON.stringify(body)); };
    const url = new URL(req.url, 'http://x');
    if (req.method === 'GET' && url.pathname === '/') {
      res.writeHead(200, { 'Content-Type': 'text/html' });
      return res.end(fs.readFileSync(path.join(__dirname, '..', 'public', 'index.html')));
    }
    if (req.method === 'GET' && url.pathname === '/login.html') {
      res.writeHead(200, { 'Content-Type': 'text/html' });
      return res.end(fs.readFileSync(path.join(__dirname, '..', 'public', 'login.html')));
    }
    if (req.method === 'POST' && url.pathname === '/api/login') {
      return readBody(req, async data => {
        let b; try { b = JSON.parse(data || '{}'); } catch { return send(400, { error: 'invalid JSON' }); }
        const u = users.find(x => x.username === b.username);
        if (!u || !(await verifyPassword(b.password || '', u.passwordHash))) return send(401, { error: 'invalid credentials' });
        send(200, { token: sessions.create(u.username) });
      });
    }
    if (url.pathname.startsWith('/api/todos') && !sessions.user(req.headers.authorization)) return send(401, { error: 'unauthorized' });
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
  const usersFile = path.join(__dirname, '..', 'users.json');
  const users = fs.existsSync(usersFile) ? JSON.parse(fs.readFileSync(usersFile, 'utf8')) : [];
  createServer(store, { users }).listen(process.env.PORT || 3000, () => console.log('http://localhost:' + (process.env.PORT || 3000)));
}
module.exports = { createServer };
