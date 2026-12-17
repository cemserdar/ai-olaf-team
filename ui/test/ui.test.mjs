// Olaf UI testleri: node --test ui/test/  (bağımlılık yok, gerçek model çağrısı yok)
import test from 'node:test';
import assert from 'node:assert/strict';
import fs from 'node:fs';
import os from 'node:os';
import path from 'node:path';
import http from 'node:http';
import { fileURLToPath } from 'node:url';
import { findRoot, readState, readBoard } from '../lib/olaf-state.mjs';
import { ClaudeSession, summarize } from '../lib/claude-driver.mjs';
import { createServer } from '../server.mjs';

const HERE = path.dirname(fileURLToPath(import.meta.url));
const FAKE = path.join(HERE, 'fake-claude.mjs');

function project() {
  const root = fs.mkdtempSync(path.join(os.tmpdir(), 'olaf-ui-'));
  const o = path.join(root, '.olaf');
  fs.mkdirSync(path.join(o, 'memory'), { recursive: true });
  fs.mkdirSync(path.join(o, 'base-agents'), { recursive: true });
  fs.mkdirSync(path.join(root, '.claude', 'agents'), { recursive: true });
  fs.mkdirSync(path.join(root, 'src', 'deep'), { recursive: true });
  fs.writeFileSync(path.join(o, 'OLAF.md'), '# Olaf\n');
  fs.writeFileSync(path.join(o, 'version'), 'version=2.8.0\ncommit=abc\n');
  fs.writeFileSync(path.join(o, 'config'), '\uFEFFide=claude\nprofile=custom\nagents=pm,backend,docs\nmodel.backend=large\nbudget.limit=50000\n');
  fs.writeFileSync(path.join(o, 'agents.tsv'), '# yorum\npm\t01\tlarge\tProje Yöneticisi\tPlan için.\nbackend\t04\tmedium\tBackend Uzmanı\tAPI için.\ndocs\t14\tsmall\tTeknik Yazar\tREADME için.\nqa\t12\tmedium\tTest\tTest için.\n');
  fs.writeFileSync(path.join(o, 'base-agents', '14-docs-agent.md'), '# docs\n');
  fs.writeFileSync(path.join(root, '.claude', 'agents', 'olaf-backend.md'), '---\nname: olaf-backend\n---\n');
  fs.writeFileSync(path.join(root, 'CLAUDE.md'), '<!-- >>> AI OLAF TEAM >>> -->\n');
  fs.writeFileSync(path.join(o, 'memory', 'active-sprint.md'), [
    '# ACTIVE SPRINT - Sprint 02 - Giriş ekranı', '', '## KEY: sprint-goal', 'Kullanıcı giriş yapabilsin', '',
    '## KEY: task-board',
    '| Kulvar / Faz | Görev ID | Açıklama | Ajan | Bağımlılık | Mod | Durum | Çıktı |',
    '| :--- | :--- | :--- | :--- | :--- | :--- | :---: | :--- |',
    '| Faz 1 | `TASK-01` | API yaz | `@backend` | - | Paralel | Devam | - |',
    '| Faz 1 | `TASK-02` | README | `@docs` | TASK-01 | Sıralı | Bekliyor | - |',
    '', '## KEY: communication-notes', '- -', ''].join('\n'));
  return root;
}

test('olaf-state: kök bulma, ajanlar, ayarlar, pano', () => {
  const root = project();
  assert.equal(findRoot(path.join(root, 'src', 'deep')), root);
  assert.equal(findRoot(os.tmpdir() === '/' ? '/' : path.parse(os.tmpdir()).root), null);
  const s = readState(root);
  assert.equal(s.version, '2.8.0');
  assert.equal(s.ide, 'claude');
  assert.deepEqual(s.agents.map(a => a.key), ['pm', 'backend', 'docs']); // qa seçili değil
  const backend = s.agents.find(a => a.key === 'backend');
  assert.equal(backend.tier, 'large'); // config'teki model.backend
  assert.equal(backend.claudeAgent, true);
  const docs = s.agents.find(a => a.key === 'docs');
  assert.equal(docs.claudeAgent, false);
  assert.ok(docs.baseFile.endsWith('14-docs-agent.md'));
  assert.deepEqual(s.budget, { limit: 50000, warnPct: 80 });
  assert.equal(s.claudeBridge, true);
  const b = readBoard(root);
  assert.equal(b.goal, 'Kullanıcı giriş yapabilsin');
  assert.match(b.title, /Sprint 02/);
  assert.deepEqual(b.rows.map(r => [r.id, r.agent, r.status]), [['TASK-01', 'backend', 'Devam'], ['TASK-02', 'docs', 'Bekliyor']]);
});

test('driver: argümanlar ajan köprüsüne göre seçilir', () => {
  const cwd = project();
  const st = readState(cwd);
  const a1 = new ClaudeSession({ cwd, agent: st.agents.find(a => a.key === 'backend'), model: 'haiku', permissionMode: 'acceptEdits' }).args();
  assert.ok(a1.includes('--permission-prompt-tool') && a1.includes('stdio'));
  assert.deepEqual(a1.slice(a1.indexOf('--agent'), a1.indexOf('--agent') + 2), ['--agent', 'olaf-backend']);
  assert.equal(a1[a1.indexOf('--model') + 1], 'haiku');
  assert.equal(a1[a1.indexOf('--permission-mode') + 1], 'acceptEdits');
  const a2 = new ClaudeSession({ cwd, agent: st.agents.find(a => a.key === 'docs') }).args();
  assert.ok(!a2.includes('--agent'));
  assert.ok(a2[a2.indexOf('--append-system-prompt-file') + 1].endsWith('14-docs-agent.md'));
  assert.equal(summarize('Write', { file_path: path.join('a', 'b', 'c', 'd.txt') }), 'b/c/d.txt');
});

function collect(s) {
  const events = [];
  s.on('event', e => events.push(e));
  const until = (pred, ms = 5000) => new Promise((resolve, reject) => {
    const t0 = Date.now();
    const iv = setInterval(() => {
      const hit = events.find(pred);
      if (hit) { clearInterval(iv); resolve(hit); } else if (Date.now() - t0 > ms) { clearInterval(iv); reject(new Error('zaman aşımı: ' + JSON.stringify(events.map(e => e.type)))); }
    }, 10);
  });
  return { events, until };
}

test('driver: mesaj, akış, token, izin ve kapanma', async () => {
  const cwd = project();
  const s = new ClaudeSession({ cwd, bin: FAKE }).start();
  const { events, until } = collect(s);
  await until(e => e.type === 'session');
  assert.equal(s.sessionId, 'fake-session-1');

  s.send('merhaba');
  assert.equal(s.busy, true);
  await until(e => e.type === 'result');
  assert.ok(events.some(e => e.type === 'delta' && e.text === 'yan'));
  assert.ok(events.some(e => e.type === 'text' && e.text === 'yankı: merhaba'));
  assert.equal(s.busy, false);
  assert.equal(s.usage.context, 1215);
  assert.equal(s.usage.turns, 1);
  assert.equal(s.usage.cacheRead, 1000);

  s.send('dosya yaz');
  const p = await until(e => e.type === 'permission');
  assert.equal(p.tool, 'Write');
  assert.equal(p.canAlways, true);
  assert.equal(p.summary, 'a/b/c.txt');
  assert.equal(s.answer('yok', true), false);
  assert.equal(s.answer(p.id, true, true), true);
  await until(e => e.type === 'text' && /izin geldi \(kalıcı\)/.test(e.text));
  assert.ok(events.some(e => e.type === 'tool_result' && !e.isError));

  s.send('giris');
  const err = await until(e => e.type === 'error');
  assert.equal(err.code, 'authentication_failed');
  assert.match(err.text, /giriş yap/);

  s.send('cik');
  const ex = await until(e => e.type === 'exit');
  assert.equal(ex.code, 3);
  assert.equal(s.closed, true);
  assert.equal(s.send('x'), false);
});

test('driver: claude kurulu değilse anlaşılır hata', async () => {
  const s = new ClaudeSession({ cwd: os.tmpdir(), bin: 'olaf-olmayan-claude-xyz' }).start();
  const { until } = collect(s);
  const e = await until(x => x.type === 'error');
  assert.equal(e.code, 'claude_missing');
});

function req(port, method, p, { token, body, host } = {}) {
  return new Promise((resolve, reject) => {
    const r = http.request({ host: '127.0.0.1', port, method, path: p, headers: { host: host || `127.0.0.1:${port}`, 'content-type': 'application/json', ...(token ? { 'x-olaf-token': token } : {}) } }, res => {
      let b = ''; res.setEncoding('utf8'); res.on('data', d => { b += d; }); res.on('end', () => resolve({ status: res.statusCode, headers: res.headers, body: b }));
    });
    r.on('error', reject);
    if (body) r.write(JSON.stringify(body));
    r.end();
  });
}

test('sunucu: güvenlik, durum, sohbet ve izin akışı', async () => {
  const root = project();
  const argsFile = path.join(root, 'args.json');
  process.env.OLAF_FAKE_ARGS = argsFile;
  const { server, token } = createServer({ root, claudeBin: FAKE });
  await new Promise(r => server.listen(0, '127.0.0.1', r));
  const port = server.address().port;
  try {
    assert.equal((await req(port, 'GET', '/api/state')).status, 401);
    assert.equal((await req(port, 'GET', '/api/state', { token: 'yanlis' })).status, 401);
    assert.equal((await req(port, 'GET', '/api/state', { token, host: 'evil.example' })).status, 403);
    assert.equal((await req(port, 'GET', '/../server.mjs')).status, 404);
    const page = await req(port, 'GET', '/');
    assert.equal(page.status, 200);
    assert.match(page.headers['content-security-policy'], /default-src 'self'/);

    const st = JSON.parse((await req(port, 'GET', '/api/state', { token })).body);
    assert.equal(st.project, path.basename(root));
    assert.equal(st.agents.length, 3);
    assert.equal(st.session, null);

    // SSE dinleyicisi
    const events = [];
    const sse = http.get({ host: '127.0.0.1', port, path: `/api/events?t=${token}`, headers: { host: `127.0.0.1:${port}` } }, res => {
      let buf = ''; res.setEncoding('utf8');
      res.on('data', d => { buf += d; let i; while ((i = buf.indexOf('\n\n')) >= 0) { const chunk = buf.slice(0, i); buf = buf.slice(i + 2); const dl = chunk.split('\n').find(l => l.startsWith('data: ')); if (dl) events.push(JSON.parse(dl.slice(6))); } });
    });
    const until = (pred, ms = 5000) => new Promise((resolve, reject) => {
      const t0 = Date.now();
      const iv = setInterval(() => { const h = events.find(pred); if (h) { clearInterval(iv); resolve(h); } else if (Date.now() - t0 > ms) { clearInterval(iv); reject(new Error('zaman aşımı: ' + events.map(e => e.type).join(','))); } }, 10);
    });

    assert.equal((await req(port, 'POST', '/api/send', { token, body: { text: '' } })).status, 400);
    assert.equal((await req(port, 'POST', '/api/session', { token, body: { agent: 'yok' } })).status, 500);
    // İlk mesaj oturumu seçili ayarlarla başlatır
    const r1 = await req(port, 'POST', '/api/send', { token, body: { text: 'selam', config: { agent: 'backend', model: 'opus', permissionMode: 'bilinmeyen' } } });
    assert.equal(r1.status, 200);
    await until(e => e.type === 'text' && e.text === 'yankı: selam');
    const args = JSON.parse(fs.readFileSync(argsFile, 'utf8'));
    assert.ok(args.includes('olaf-backend'));
    assert.equal(args[args.indexOf('--permission-mode') + 1], 'default');
    assert.equal(args[args.indexOf('--model') + 1], 'opus');

    await req(port, 'POST', '/api/send', { token, body: { text: 'dosya yaz' } });
    const p = await until(e => e.type === 'permission');
    assert.equal((await req(port, 'POST', '/api/send', { token, body: { text: 'araya' } })).status, 409);
    assert.equal((await req(port, 'POST', '/api/permission', { token, body: { id: p.id, allow: false } })).status, 200);
    await until(e => e.type === 'text' && e.text === 'izin yok');

    const st2 = JSON.parse((await req(port, 'GET', '/api/state', { token })).body);
    assert.equal(st2.session.id, 'fake-session-1');
    assert.equal(st2.session.usage.turns, 2);

    // Yeni sohbet: ajansız, plan modu; CLAUDE.md köprüsü olduğu için ek istem yok
    await req(port, 'POST', '/api/session', { token, body: { agent: '', permissionMode: 'plan' } });
    await until(e => e.type === 'reset' && e.config.permissionMode === 'plan');
    await new Promise(r => setTimeout(r, 300));
    const args2 = JSON.parse(fs.readFileSync(argsFile, 'utf8'));
    assert.ok(!args2.includes('--agent') && !args2.includes('--append-system-prompt'));
    sse.destroy();
  } finally {
    server.close();
    delete process.env.OLAF_FAKE_ARGS;
  }
});
