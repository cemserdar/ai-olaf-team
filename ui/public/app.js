// Olaf UI istemcisi. Bağımlılık yok. Gelen her metin önce HTML'den kaçırılır.
const $ = id => document.getElementById(id);
const params = new URLSearchParams(location.search);
if (params.get('t')) { sessionStorage.setItem('olaf-token', params.get('t')); history.replaceState(null, '', '/'); }
const TOKEN = sessionStorage.getItem('olaf-token') || '';

let state = null;
let busy = false;
let current = null; // akan asistan mesajı
const tools = new Map();
const perms = new Map();

async function api(path, body) {
  const res = await fetch(path, { method: body ? 'POST' : 'GET', headers: { 'x-olaf-token': TOKEN, 'content-type': 'application/json' }, body: body ? JSON.stringify(body) : undefined });
  const data = await res.json().catch(() => ({}));
  if (!res.ok) throw new Error(data.error || res.statusText);
  return data;
}

const esc = s => String(s).replace(/[&<>"']/g, c => ({ '&': '&amp;', '<': '&lt;', '>': '&gt;', '"': '&quot;', "'": '&#39;' }[c]));
function md(text) {
  const parts = esc(text).split(/```[^\n]*\n?/);
  return parts.map((p, i) => i % 2 ? `<pre>${p}</pre>` : p
    .replace(/`([^`\n]+)`/g, '<code>$1</code>')
    .replace(/\*\*([^*\n]+)\*\*/g, '<strong>$1</strong>')
    .replace(/^#{1,6}\s+(.*)$/gm, '<strong>$1</strong>')
    .replace(/\n/g, '<br>')).join('');
}

const log = $('log');
const atBottom = () => log.scrollHeight - log.scrollTop - log.clientHeight < 80;
function add(el) { const stick = atBottom(); log.append(el); if (stick) log.scrollTop = log.scrollHeight; return el; }
function div(cls, html) { const d = document.createElement('div'); d.className = cls; if (html != null) d.innerHTML = html; return d; }
function line(text, cls = '') { return add(div(`line ${cls}`, esc(text))); }

function setBusy(b) {
  busy = b;
  $('send').disabled = b; $('interrupt').disabled = !b;
  const s = $('status'); s.textContent = b ? 'çalışıyor' : 'hazır'; s.className = `pill ${b ? 'busy' : 'ok'}`;
}

function fmt(n) { return n >= 1000 ? `${(n / 1000).toFixed(n >= 10000 ? 0 : 1)}k` : String(n); }
function showUsage(u) {
  if (!u) return;
  const limit = state?.budget?.limit || 0;
  const bar = $('meter-bar');
  if (limit > 0) {
    const pct = Math.min(100, Math.round(u.context / limit * 100));
    bar.style.width = `${pct}%`;
    bar.className = pct >= 100 ? 'over' : pct >= (state.budget.warnPct || 80) ? 'warn' : '';
    $('meter-text').textContent = `Bağlam: ${fmt(u.context)} / ${fmt(limit)} token (%${pct})`;
  } else {
    bar.style.width = '0'; $('meter-text').textContent = `Bağlam: ${fmt(u.context)} token (bütçe kapalı)`;
  }
  $('usage-text').textContent = `Bu sohbet: ${u.turns} tur · yeni giriş ${fmt(u.input)} · önbellekten ${fmt(u.cacheRead)} · önbelleğe yazılan ${fmt(u.cacheWrite)} · çıkış ${fmt(u.output)}`;
}

function onEvent(ev) {
  switch (ev.type) {
    case 'reset':
      log.innerHTML = ''; current = null; tools.clear(); perms.clear();
      line(`Yeni sohbet: ${ev.agent ? '@' + ev.agent.key + ' (' + ev.agent.role + ')' : 'Olaf (ajan seçimini Olaf yapar)'}${ev.config.model ? ' · model ' + ev.config.model : ''}`);
      setBusy(false); showUsage({ context: 0, input: 0, output: 0, cacheRead: 0, cacheWrite: 0, turns: 0 });
      break;
    case 'session': line(`Claude Code oturumu açıldı${ev.model ? ' · ' + ev.model : ''}`); break;
    case 'user': current = null; add(div('msg user', md(ev.text))); setBusy(true); break;
    case 'delta':
      if (!current) { current = add(div('msg')); current.dataset.raw = ''; }
      current.dataset.raw += ev.text; current.textContent = current.dataset.raw;
      if (atBottom()) log.scrollTop = log.scrollHeight;
      break;
    case 'text':
      if (ev.sub) { add(div('msg sub', md(ev.text))); break; }
      if (!current) current = add(div('msg'));
      current.innerHTML = md(ev.text); current = null;
      break;
    case 'tool': {
      current = null;
      const el = line(`${ev.sub ? '  ↳ ' : ''}▸ ${ev.name}${ev.summary ? ': ' + ev.summary : ''}`);
      tools.set(ev.id, el);
      break;
    }
    case 'tool_result': {
      const el = tools.get(ev.id);
      if (el) {
        if (ev.isError) el.classList.add('err');
        if (ev.preview) { const d = document.createElement('details'); d.innerHTML = `<summary>${ev.isError ? 'hata' : 'sonuç'}</summary><pre>${esc(ev.preview)}</pre>`; el.append(d); }
      }
      break;
    }
    case 'permission': {
      current = null;
      const card = add(div('perm'));
      card.innerHTML = `<strong>İzin isteniyor: ${esc(ev.tool)}</strong>${ev.reason ? `<p class="small muted">${esc(ev.reason)}</p>` : ''}<pre>${esc(ev.summary || JSON.stringify(ev.input, null, 2))}</pre>`;
      const row = div('row');
      const btn = (label, allow, always, cls = '') => { const b = document.createElement('button'); b.textContent = label; b.className = cls; b.onclick = () => answer(ev.id, allow, always); row.append(b); };
      btn('İzin ver', true, false, 'primary');
      if (ev.canAlways) btn('Bu sohbette hep izin ver', true, true);
      btn('Reddet', false, false);
      card.append(row); perms.set(ev.id, card);
      break;
    }
    case 'permission_done': case 'permission_cancel': {
      const card = perms.get(ev.id);
      if (card) { card.classList.add('done'); card.querySelectorAll('button').forEach(b => { b.disabled = true; }); card.append(div('small muted', ev.type === 'permission_cancel' ? 'İptal edildi.' : ev.allow ? 'İzin verildi.' : 'Reddedildi.')); }
      break;
    }
    case 'usage': showUsage(ev.usage); break;
    case 'result':
      current = null; setBusy(false); showUsage(ev.usage);
      if (ev.denials) line(`${ev.denials} işlem izin verilmediği için yapılmadı.`);
      if (ev.isError) line('Tur hata ile bitti.', 'err');
      loadState();
      break;
    case 'error': add(div('msg err', md(ev.text))); setBusy(false); break;
    case 'exit':
      setBusy(false);
      line(`Claude Code süreci kapandı${ev.code ? ' (kod ' + ev.code + ')' : ''}. Yeni mesaj aynı oturumu sürdürür.`, ev.code ? 'err' : '');
      if (ev.code && ev.stderr) line(ev.stderr, 'err');
      break;
  }
}

async function answer(id, allow, always) {
  try { await api('/api/permission', { id, allow, always }); } catch (e) { line(e.message, 'err'); }
}

function renderState() {
  $('project').textContent = `${state.project}${state.version ? ' · Olaf ' + state.version : ''}`;
  const sel = $('agent');
  const keep = sel.value;
  sel.innerHTML = '<option value="">Olaf (otomatik yönlendirme)</option>' +
    state.agents.map(a => `<option value="${esc(a.key)}">@${esc(a.key)} · ${esc(a.role)}</option>`).join('');
  sel.value = keep;
  showAgentDesc();
  const b = state.board;
  $('sprint').textContent = [b.title, b.goal].filter(Boolean).join(' · ');
  $('board').querySelector('tbody').innerHTML = b.rows.length
    ? b.rows.map(r => `<tr title="${esc(r.desc)}"><td>${esc(r.id)}</td><td>${esc(r.agent)}</td><td>${esc(r.status)}</td></tr>`).join('')
    : '<tr><td colspan="3" class="muted">Panoda görev yok. /pm ile plan çıkarabilirsin.</td></tr>';
}

function showAgentDesc() {
  const a = state?.agents.find(x => x.key === $('agent').value);
  $('agent-desc').textContent = a ? `${a.when || a.role + '.'} Model katmanı: ${a.tier}.` : 'Ajan seçmezsen Olaf isteği uygun ajana kendisi yönlendirir.';
}

async function loadState() {
  try { state = await api('/api/state'); renderState(); if (state.session?.usage) showUsage(state.session.usage); }
  catch (e) { $('status').textContent = 'bağlantı yok'; $('status').className = 'pill bad'; line(e.message, 'err'); }
}

const choice = () => ({ agent: $('agent').value, model: $('model').value, permissionMode: $('mode').value });
async function newSession() {
  try { await api('/api/session', choice()); }
  catch (e) { line(e.message, 'err'); }
}

async function send(text) {
  if (!text.trim() || busy) return;
  try { await api('/api/send', { text, config: choice() }); } catch (e) { line(e.message, 'err'); }
}

$('composer').addEventListener('submit', e => { e.preventDefault(); const t = $('input').value; $('input').value = ''; send(t); });
$('input').addEventListener('keydown', e => { if (e.key === 'Enter' && (e.ctrlKey || e.metaKey)) { e.preventDefault(); $('composer').requestSubmit(); } });
$('interrupt').onclick = () => api('/api/interrupt', {}).catch(e => line(e.message, 'err'));
$('new').onclick = newSession;
$('agent').onchange = showAgentDesc;
$('refresh').onclick = loadState;
$('handover').onclick = () => send('/context-handover');
$('compact').onclick = () => send('/olaf-compact');

if (!TOKEN) {
  line('Erişim anahtarı yok. Terminalde olaf-ui komutunun yazdığı adresi aç.', 'err');
} else {
  await loadState();
  const es = new EventSource(`/api/events?t=${encodeURIComponent(TOKEN)}`);
  es.onopen = () => {
    log.innerHTML = ''; current = null; setBusy(!!state?.session?.busy);
    if (!state?.session) line('Ajanı seç ve yaz; ilk mesajda Claude Code başlatılır.');
  };
  es.onmessage = m => onEvent(JSON.parse(m.data));
  es.onerror = () => { $('status').textContent = 'bağlantı koptu'; $('status').className = 'pill bad'; };
}
