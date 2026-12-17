#!/usr/bin/env node
// Testler için sahte `claude`: stream-json protokolünün Olaf UI'nin kullandığı kısmını taklit eder.
// Argümanları OLAF_FAKE_ARGS dosyasına yazar. Gerçek modele bağlanmaz.
import fs from 'node:fs';
import readline from 'node:readline';

if (process.env.OLAF_FAKE_ARGS) fs.writeFileSync(process.env.OLAF_FAKE_ARGS, JSON.stringify(process.argv.slice(2)));
const sid = 'fake-session-1';
const out = m => process.stdout.write(JSON.stringify(m) + '\n');
const usage = (i, o) => ({ input_tokens: i, output_tokens: o, cache_read_input_tokens: 1000, cache_creation_input_tokens: 200 });
const reply = text => {
  out({ type: 'stream_event', parent_tool_use_id: null, event: { type: 'content_block_delta', delta: { type: 'text_delta', text: text.slice(0, 3) } } });
  out({ type: 'assistant', parent_tool_use_id: null, message: { role: 'assistant', usage: usage(10, 5), content: [{ type: 'text', text }] } });
  out({ type: 'result', subtype: 'success', is_error: false, duration_ms: 5, total_cost_usd: 0.001, usage: usage(10, 5), permission_denials: [] });
};

out({ type: 'system', subtype: 'init', session_id: sid, model: 'fake-model', cwd: process.cwd() });
const waiting = new Map();
readline.createInterface({ input: process.stdin }).on('line', l => {
  const m = JSON.parse(l);
  if (m.type === 'control_response') {
    const k = waiting.get(m.response.request_id);
    if (!k) return;
    waiting.delete(m.response.request_id);
    const allowed = m.response.response.behavior === 'allow';
    out({ type: 'user', parent_tool_use_id: null, message: { role: 'user', content: [{ type: 'tool_result', tool_use_id: 'tool-1', is_error: !allowed, content: allowed ? 'yazıldı' : 'reddedildi' }] } });
    reply(allowed ? `izin geldi${m.response.response.updatedPermissions ? ' (kalıcı)' : ''}` : 'izin yok');
    return;
  }
  if (m.type === 'control_request' && m.request.subtype === 'interrupt') {
    out({ type: 'control_response', response: { subtype: 'success', request_id: m.request_id } });
    out({ type: 'result', subtype: 'error_during_execution', is_error: true, usage: usage(0, 0), permission_denials: [] });
    return;
  }
  if (m.type !== 'user') return;
  const text = String(m.message.content);
  if (text === 'giris') {
    out({ type: 'assistant', error: 'authentication_failed', is_api_error_message: true, parent_tool_use_id: null, message: { role: 'assistant', content: [{ type: 'text', text: 'Not logged in' }] } });
    out({ type: 'result', subtype: 'success', is_error: true, usage: usage(0, 0), permission_denials: [] });
  } else if (text === 'dosya yaz') {
    out({ type: 'assistant', parent_tool_use_id: null, message: { role: 'assistant', usage: usage(10, 5), content: [{ type: 'tool_use', id: 'tool-1', name: 'Write', input: { file_path: '/p/a/b/c.txt', content: 'x' } }] } });
    waiting.set('req-1', true);
    out({ type: 'control_request', request_id: 'req-1', request: { subtype: 'can_use_tool', tool_name: 'Write', input: { file_path: '/p/a/b/c.txt', content: 'x' }, permission_suggestions: [{ type: 'addRules', rules: [{ toolName: 'Write' }], behavior: 'allow', destination: 'localSettings' }] } });
  } else if (text === 'cik') {
    process.exit(3);
  } else {
    reply(`yankı: ${text}`);
  }
});
