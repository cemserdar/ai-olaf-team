#!/usr/bin/env node
// @ts-check
// Olaf UI: yerel web arayüzü. Yalnızca 127.0.0.1'i dinler, adresteki rastgele anahtar olmadan
// API'ye erişilmez. Modele kendisi bağlanmaz; kurulu `claude` komutunu çalıştırır.
//
// Kullanım: node ui/server.mjs [--root <proje>] [--port 4747] [--no-open]
// Ortam: OLAF_CLAUDE_BIN (varsayılan: claude), OLAF_UI_PORT
import http from 'node:http';
import fs from 'node:fs';
import path from 'node:path';
import { randomBytes } from 'node:crypto';
import { spawn } from 'node:child_process';
import { fileURLToPath } from 'node:url';
import { findRoot, readState } from './lib/olaf-state.mjs';
import { ClaudeSession } from './lib/claude-driver.mjs';

const HERE = path.dirname(fileURLToPath(import.meta.url));
const PUBLIC = path.join(HERE, 'public');
const MIME = { '.html': 'text/html; charset=utf-8', '.js': 'text/javascript; charset=utf-8', '.css': 'text/css; charset=utf-8', '.svg': 'image/svg+xml' };
const MODES = new Set(['default', 'acceptEdits', 'plan']);
const MODELS = new Set(['', 'haiku', 'sonnet', 'opus']);

function cleanConfig(b) {
  return {
    agent: typeof b.agent === 'string' && b.agent ? b.agent : null,
    model: MODELS.has(b.model || '') ? b.model || '' : '',
    permissionMode: MODES.has(b.permissionMode) ? b.permissionMode : 'default',
  };
}

export function createServer({ root, token = randomBytes(18).toString('hex'), claudeBin = process.env.OLAF_CLAUDE_BIN || 'claude', log = () => {} }) {
  /** @type {ClaudeSession|null} */
  let session = null;
  /** @type {{seq:number, ev:any}[]} */
  let history = [];
  let seq = 0;
  /** @type {Set<http.ServerResponse>} */
  const clients = new Set();
  let lastConfig = null;

  const broadcast = ev => {
    const item = { seq: ++seq, ev };
    // Akış parçaları (delta) geçmişe yazılmaz; sayfa yenilenince tam metin zaten gelir.
    if (ev.type !== 'delta') { history.push(item); if (history.length > 800) history = history.slice(-600); }
    const data = `id: ${item.seq}\ndata: ${JSON.stringify(ev)}\n\n`;
    for (const c of clients) c.write(data);
  };

  function startSession(cfg, resume) {
    if (session) { session.removeAllListeners('event'); session.stop(); }
    const state = readState(root);
    const agent = cfg.agent ? state.agents.find(a => a.key === cfg.agent) || null : null;
    if (cfg.agent && !agent) throw new Error(`Bilinmeyen ajan: ${cfg.agent}`);
    const appendPrompt = state.claudeBridge ? undefined
      : 'Bu projede AI Olaf Team kurulu. Göreve başlamadan önce .olaf/OLAF.md dosyasını oku ve protokole uy.';
    session = new ClaudeSession({ cwd: root, bin: claudeBin, agent, model: cfg.model || undefined, permissionMode: cfg.permissionMode, resume, appendPrompt });
    session.on('event', ev => broadcast(ev));
    history = [];
    lastConfig = cfg;
    broadcast({ type: 'reset', config: cfg, agent: agent ? { key: agent.key, role: agent.role } : null });
    session.start();
    return session;
  }

  const json = (res, code, body) => {
    res.writeHead(code, { 'content-type': 'application/json; charset=utf-8', 'cache-control': 'no-store' });
    res.end(JSON.stringify(body));
  };

  const readBody = req => new Promise((resolve, reject) => {
    let b = '';
    req.setEncoding('utf8');
    req.on('data', d => { b += d; if (b.length > 1e6) { reject(new Error('çok büyük')); req.destroy(); } });
    req.on('end', () => { try { resolve(b ? JSON.parse(b) : {}); } catch (e) { reject(e); } });
  });

  const server = http.createServer(async (req, res) => {
    const url = new URL(req.url || '/', 'http://127.0.0.1');
    // DNS rebinding koruması: yalnızca yerel ana makine adları.
    const host = String(req.headers.host || '').replace(/:\d+$/, '');
    if (!['127.0.0.1', 'localhost', '[::1]'].includes(host)) { res.writeHead(403); res.end('forbidden host'); return; }
    res.setHeader('x-content-type-options', 'nosniff');
    res.setHeader('referrer-policy', 'no-referrer');

    if (!url.pathname.startsWith('/api/')) {
      const name = url.pathname === '/' ? 'index.html' : url.pathname.slice(1);
      const file = path.join(PUBLIC, path.normalize(name).replace(/^(\.\.[/\\])+/, ''));
      if (!file.startsWith(PUBLIC + path.sep) || !fs.existsSync(file)) { res.writeHead(404); res.end('yok'); return; }
      res.writeHead(200, { 'content-type': MIME[path.extname(file)] || 'application/octet-stream',
        'content-security-policy': "default-src 'self'; style-src 'self'; script-src 'self'; connect-src 'self'; img-src 'self' data:; frame-ancestors 'none'",
        'cache-control': 'no-store' });
      fs.createReadStream(file).pipe(res);
      return;
    }

    const given = req.headers['x-olaf-token'] || url.searchParams.get('t');
    if (given !== token) return json(res, 401, { error: 'Geçersiz anahtar. Terminalde yazan adresi kullan.' });
    const origin = req.headers.origin;
    if (origin && !/^http:\/\/(127\.0\.0\.1|localhost)(:\d+)?$/.test(origin)) return json(res, 403, { error: 'origin' });

    try {
      if (req.method === 'GET' && url.pathname === '/api/state') {
        return json(res, 200, { ...readState(root), session: session && !session.closed
          ? { id: session.sessionId, busy: session.busy, usage: session.usage, config: lastConfig } : null });
      }
      if (req.method === 'GET' && url.pathname === '/api/events') {
        res.writeHead(200, { 'content-type': 'text/event-stream; charset=utf-8', 'cache-control': 'no-store', connection: 'keep-alive' });
        res.write(': olaf\n\n');
        for (const item of history) res.write(`id: ${item.seq}\ndata: ${JSON.stringify(item.ev)}\n\n`);
        clients.add(res);
        const ping = setInterval(() => res.write(': ping\n\n'), 25000);
        req.on('close', () => { clearInterval(ping); clients.delete(res); });
        return;
      }
      if (req.method !== 'POST') return json(res, 405, { error: 'POST' });
      const body = await readBody(req);
      switch (url.pathname) {
        case '/api/session': {
          const cfg = cleanConfig(body);
          const resume = body.resume && session?.sessionId ? session.sessionId : undefined;
          startSession(cfg, resume);
          return json(res, 200, { ok: true, config: cfg });
        }
        case '/api/send': {
          const text = String(body.text || '').trim();
          if (!text) return json(res, 400, { error: 'boş mesaj' });
          if (!session || session.closed) {
            // Süreç kapandıysa aynı oturumu sürdürerek yeniden başlat (geçmiş Claude Code'da kalır).
            const prev = session?.sessionId;
            startSession(lastConfig || cleanConfig(body.config || {}), prev || undefined);
          }
          if (session?.busy) return json(res, 409, { error: 'Önceki iş sürüyor. Bitmesini bekle ya da Durdur.' });
          session?.send(text);
          return json(res, 200, { ok: true });
        }
        case '/api/permission': {
          const ok = !!session?.answer(String(body.id || ''), !!body.allow, !!body.always);
          return json(res, ok ? 200 : 404, { ok });
        }
        case '/api/interrupt': return json(res, 200, { ok: !!session?.interrupt() });
        case '/api/stop': { session?.stop(); return json(res, 200, { ok: true }); }
        default: return json(res, 404, { error: 'yok' });
      }
    } catch (e) {
      log(String(e && /** @type {any} */ (e).stack || e));
      return json(res, 500, { error: String(/** @type {any} */ (e).message || e) });
    }
  });

  server.on('close', () => { session?.stop(); for (const c of clients) c.end(); });
  return { server, token, get session() { return session; } };
}

function openBrowser(url) {
  const cmd = process.platform === 'win32' ? ['cmd', ['/c', 'start', '""', url]]
    : process.platform === 'darwin' ? ['open', [url]] : ['xdg-open', [url]];
  try { spawn(cmd[0], /** @type {string[]} */ (cmd[1]), { stdio: 'ignore', detached: true, windowsHide: true }).on('error', () => {}).unref(); } catch { /* yok say */ }
}

function parseArgs(argv) {
  const o = { root: process.cwd(), port: Number(process.env.OLAF_UI_PORT || 4747), open: true };
  for (let i = 0; i < argv.length; i++) {
    const a = argv[i];
    if (a === '--root') o.root = argv[++i];
    else if (a === '--port') o.port = Number(argv[++i]);
    else if (a === '--no-open') o.open = false;
    else if (a === '-h' || a === '--help') {
      console.log('Kullanım: olaf-ui [--root <proje>] [--port 4747] [--no-open]\nOlaf arayüzünü tarayıcıda açar; kurulu Claude Code ile kendi aboneliğinle çalışır.');
      process.exit(0);
    } else { console.error(`Bilinmeyen parametre: ${a}`); process.exit(2); }
  }
  return o;
}

if (process.argv[1] && path.resolve(process.argv[1]) === fileURLToPath(import.meta.url)) {
  const o = parseArgs(process.argv.slice(2));
  const root = findRoot(o.root);
  if (!root) {
    console.error(`HATA: ${path.resolve(o.root)} ve üstünde .olaf/ yok. Önce projede olaf-init çalıştır.`);
    process.exit(2);
  }
  const { server, token } = createServer({ root, log: m => console.error(m) });
  const listen = port => server.listen(port, '127.0.0.1');
  let tries = 0;
  server.on('error', err => {
    if (/** @type {any} */ (err).code === 'EADDRINUSE' && tries++ < 10) listen(o.port + tries);
    else { console.error(String(err)); process.exit(1); }
  });
  server.on('listening', () => {
    const addr = /** @type {import('node:net').AddressInfo} */ (server.address());
    const url = `http://127.0.0.1:${addr.port}/?t=${token}`;
    console.log(`Olaf UI hazır: ${url}`);
    console.log(`Proje: ${root}`);
    console.log('Kapatmak için Ctrl+C. Bu adresi paylaşma; içindeki anahtar oturuma erişim verir.');
    if (o.open) openBrowser(url);
  });
  listen(o.port);
  const bye = () => { server.close(); setTimeout(() => process.exit(0), 300).unref(); };
  process.on('SIGINT', bye); process.on('SIGTERM', bye);
}
