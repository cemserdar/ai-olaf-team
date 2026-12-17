// @ts-check
// Kullanıcının kurulu Claude Code CLI'ını (değiştirilmemiş `claude` komutu) arka planda
// açık tutar ve stream-json protokolüyle konuşur. Giriş bilgisine (token, ~/.claude) dokunmaz:
// oturum, kullanıcının `claude` ile kendi yaptığı girişle çalışır ve aboneliğinden düşer.
import { spawn, execFileSync } from 'node:child_process';
import { EventEmitter } from 'node:events';
import { randomUUID } from 'node:crypto';
import path from 'node:path';

/** Windows'ta `claude` bir .cmd olabilir; tam yolunu bulur. */
export function resolveClaude(bin = 'claude') {
  if (process.platform !== 'win32' || /[\\/]/.test(bin)) return bin;
  try {
    const hits = execFileSync('where', [bin], { encoding: 'utf8' }).split(/\r?\n/).filter(Boolean);
    return hits.find(h => /\.exe$/i.test(h)) || hits.find(h => /\.(cmd|bat)$/i.test(h)) || bin;
  } catch { return bin; }
}

/** cmd.exe için tırnaklama (yalnızca .cmd/.bat başlatırken kullanılır). */
const winQuote = a => /^[A-Za-z0-9_\-.:\\/=]+$/.test(a) ? a : `"${a.replace(/"/g, '""')}"`;

/**
 * Bir Olaf sohbeti = açık kalan tek bir `claude -p` süreci. İstem önbelleği korunur,
 * geçmiş her mesajda yeniden gönderilmez.
 */
export class ClaudeSession extends EventEmitter {
  /**
   * @param {{cwd:string, bin?:string, binArgs?:string[], agent?:{key:string, claudeAgent:boolean, baseFile:string|null}|null,
   *          model?:string, permissionMode?:string, resume?:string, appendPrompt?:string, env?:Record<string,string>}} opts
   */
  constructor(opts) {
    super();
    this.opts = opts;
    this.sessionId = null;
    this.busy = false;
    this.closed = false;
    /** @type {Map<string, any>} bekleyen izin istekleri */
    this.pending = new Map();
    this.usage = { context: 0, input: 0, output: 0, cacheRead: 0, cacheWrite: 0, costUsd: 0, turns: 0 };
    this.stderr = '';
  }

  args() {
    const o = this.opts;
    const a = ['-p', '--input-format', 'stream-json', '--output-format', 'stream-json', '--verbose',
      '--include-partial-messages', '--permission-prompt-tool', 'stdio'];
    if (o.model) a.push('--model', o.model);
    if (o.permissionMode) a.push('--permission-mode', o.permissionMode);
    if (o.resume) a.push('--resume', o.resume);
    if (o.agent) {
      // Olaf'ın Claude Code köprüsü varsa (.claude/agents/olaf-<ajan>.md) ana oturum o ajan olur:
      // yalnızca seçilen ajanın dosyası yüklenir.
      if (o.agent.claudeAgent) a.push('--agent', `olaf-${o.agent.key}`);
      else if (o.agent.baseFile) a.push('--append-system-prompt-file', o.agent.baseFile);
    }
    if (o.appendPrompt) a.push('--append-system-prompt', o.appendPrompt);
    return a;
  }

  start() {
    const o = this.opts;
    let bin = resolveClaude(o.bin || 'claude');
    let args = [...(o.binArgs || []), ...this.args()];
    let shell = false;
    if (/\.(m?js)$/i.test(bin)) { args = [bin, ...args]; bin = process.execPath; }
    else if (process.platform === 'win32' && /\.(cmd|bat)$/i.test(bin)) {
      shell = true; bin = winQuote(bin); args = args.map(winQuote);
    }
    this.proc = spawn(bin, args, { cwd: o.cwd, shell, stdio: ['pipe', 'pipe', 'pipe'], env: { ...process.env, ...(o.env || {}) }, windowsHide: true });
    this.proc.on('error', err => {
      const missing = /** @type {any} */ (err).code === 'ENOENT';
      this.emit('event', { type: 'error', code: missing ? 'claude_missing' : 'spawn_failed',
        text: missing ? 'Claude Code bulunamadı. Kurulum: https://code.claude.com/docs (ardından terminalde `claude` ile bir kez giriş yap).' : String(err.message) });
      this.closed = true;
    });
    let buf = '';
    this.proc.stdout.setEncoding('utf8');
    this.proc.stdout.on('data', d => {
      buf += d;
      let i;
      while ((i = buf.indexOf('\n')) >= 0) {
        const line = buf.slice(0, i).trim(); buf = buf.slice(i + 1);
        if (!line) continue;
        let m; try { m = JSON.parse(line); } catch { continue; }
        this.handle(m);
      }
    });
    this.proc.stderr.setEncoding('utf8');
    this.proc.stderr.on('data', d => { this.stderr = (this.stderr + d).slice(-4000); });
    this.proc.on('exit', code => {
      this.closed = true; this.busy = false;
      for (const id of this.pending.keys()) this.emit('event', { type: 'permission_cancel', id });
      this.pending.clear();
      this.emit('event', { type: 'exit', code, stderr: this.stderr.trim().split('\n').slice(-5).join('\n') });
    });
    return this;
  }

  write(obj) {
    if (this.closed || !this.proc) return false;
    this.proc.stdin.write(JSON.stringify(obj) + '\n');
    return true;
  }

  /** Kullanıcı mesajı (slash komutları da olur: /context-handover, /olaf-compact). */
  send(text) {
    if (!this.write({ type: 'user', message: { role: 'user', content: text }, parent_tool_use_id: null, session_id: this.sessionId || '' })) return false;
    this.busy = true;
    this.emit('event', { type: 'user', text });
    return true;
  }

  interrupt() {
    return this.write({ type: 'control_request', request_id: randomUUID(), request: { subtype: 'interrupt' } });
  }

  /**
   * İzin isteğini yanıtlar. always=true: Claude Code'un önerdiği kural yalnızca bu oturum için eklenir.
   */
  answer(id, allow, always = false) {
    const req = this.pending.get(id);
    if (!req) return false;
    this.pending.delete(id);
    const response = allow
      ? { behavior: 'allow', updatedInput: req.input,
          ...(always && req.permission_suggestions?.length
            ? { updatedPermissions: req.permission_suggestions.map(s => ({ ...s, destination: 'session' })) } : {}) }
      : { behavior: 'deny', message: 'Kullanıcı Olaf UI üzerinden reddetti.' };
    this.write({ type: 'control_response', response: { subtype: 'success', request_id: id, response } });
    this.emit('event', { type: 'permission_done', id, allow });
    return true;
  }

  stop() {
    if (this.proc && !this.closed) {
      try { this.proc.stdin.end(); } catch { /* yok say */ }
      const p = this.proc;
      setTimeout(() => { if (!this.closed) p.kill(); }, 1500).unref();
    }
  }

  handle(m) {
    const emit = e => this.emit('event', e);
    switch (m.type) {
      case 'system':
        if (m.subtype === 'init') {
          this.sessionId = m.session_id;
          emit({ type: 'session', sessionId: m.session_id, model: m.model || null, cwd: m.cwd || null, agent: m.agent || null });
        }
        break;
      case 'stream_event': {
        const ev = m.event || {};
        if (!m.parent_tool_use_id && ev.type === 'content_block_delta' && ev.delta?.type === 'text_delta') emit({ type: 'delta', text: ev.delta.text });
        break;
      }
      case 'assistant': {
        const msg = m.message || {};
        if (m.error || m.is_api_error_message) {
          const text = (msg.content || []).map(c => c.text || '').join(' ');
          emit({ type: 'error', code: m.error || 'api_error', text: m.error === 'authentication_failed'
            ? 'Claude Code giriş yapmamış. Terminalde `claude` komutunu çalıştırıp kendi hesabınla bir kez giriş yap, sonra yeni sohbet aç.' : text });
          break;
        }
        const sub = !!m.parent_tool_use_id;
        const u = msg.usage;
        if (u && !sub) {
          this.usage.context = (u.input_tokens || 0) + (u.cache_read_input_tokens || 0) + (u.cache_creation_input_tokens || 0) + (u.output_tokens || 0);
          emit({ type: 'usage', usage: { ...this.usage } });
        }
        for (const c of msg.content || []) {
          if (c.type === 'text' && c.text) emit({ type: 'text', text: c.text, sub });
          else if (c.type === 'tool_use') emit({ type: 'tool', id: c.id, name: c.name, summary: summarize(c.name, c.input), sub });
        }
        break;
      }
      case 'user': {
        for (const c of m.message?.content || []) {
          if (c.type === 'tool_result') {
            const text = Array.isArray(c.content) ? c.content.map(x => x.text || '').join('\n') : String(c.content ?? '');
            emit({ type: 'tool_result', id: c.tool_use_id, isError: !!c.is_error, preview: text.slice(0, 400) });
          }
        }
        break;
      }
      case 'control_request': {
        const r = m.request || {};
        if (r.subtype === 'can_use_tool') {
          this.pending.set(m.request_id, r);
          emit({ type: 'permission', id: m.request_id, tool: r.tool_name, summary: summarize(r.tool_name, r.input),
            input: r.input, reason: stripAnsi(r.decision_reason || ''), canAlways: !!(r.permission_suggestions?.length) && !r.suppress_always_allow_rule });
        } else {
          // Bu sürüm yalnızca izin isteklerini karşılar; diğerlerine hata yanıtı (oturum takılmasın).
          this.write({ type: 'control_response', response: { subtype: 'error', request_id: m.request_id, error: `Olaf UI desteklemiyor: ${r.subtype}` } });
        }
        break;
      }
      case 'control_cancel_request':
        if (this.pending.delete(m.request_id)) emit({ type: 'permission_cancel', id: m.request_id });
        break;
      case 'result': {
        this.busy = false;
        const u = m.usage || {};
        this.usage.input += u.input_tokens || 0;
        this.usage.output += u.output_tokens || 0;
        this.usage.cacheRead += u.cache_read_input_tokens || 0;
        this.usage.cacheWrite += u.cache_creation_input_tokens || 0;
        this.usage.costUsd += m.total_cost_usd || 0;
        this.usage.turns += 1;
        emit({ type: 'result', isError: !!m.is_error, durationMs: m.duration_ms || 0, denials: (m.permission_denials || []).length, usage: { ...this.usage } });
        break;
      }
      default: break;
    }
  }
}

function stripAnsi(s) { return String(s).replace(/\u001b\[[0-9;]*m/g, ''); }

/** Araç çağrısının tek satırlık özeti (arayüzde gösterilir, modele gitmez). */
export function summarize(name, input = {}) {
  const i = input || {};
  const rel = p => (typeof p === 'string' ? p.split(path.sep).slice(-3).join('/') : '');
  switch (name) {
    case 'Bash': return String(i.command || '').slice(0, 200);
    case 'Read': case 'Write': case 'Edit': case 'NotebookEdit': return rel(i.file_path || i.notebook_path);
    case 'Glob': case 'Grep': return String(i.pattern || '');
    case 'WebFetch': return String(i.url || '');
    case 'WebSearch': return String(i.query || '');
    case 'Task': case 'Agent': return `${i.subagent_type || ''} ${i.description || ''}`.trim();
    default: return Object.keys(i).slice(0, 3).join(', ');
  }
}
