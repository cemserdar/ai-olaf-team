#!/usr/bin/env node
// AI OLAF TEAM - olaf-eval yardımcıları (JSON, token sayımı, rapor). Bağımlılık yok.
//   node eval.js tokens <claude kayıt klasörü> <başlangıç ms> <bitiş ms>
//   node eval.js result <checks.tsv> <çıktı.json> <görev> <başlık> <bütçe> <başlangıç ms> <bitiş ms> <token|""> <kaynak> <etiket> <sürüm>
//   node eval.js report <sonuçlar klasörü> <çalıştırma> [--max-drop N] [--max-token-rise Y]
'use strict';
const fs = require('fs');
const path = require('path');

const [cmd, ...args] = process.argv.slice(2);

function walk(dir, out = []) {
  let ents = [];
  try { ents = fs.readdirSync(dir, { withFileTypes: true }); } catch { return out; }
  for (const e of ents) {
    const p = path.join(dir, e.name);
    if (e.isDirectory()) walk(p, out); else if (e.name.endsWith('.jsonl')) out.push(p);
  }
  return out;
}

// Claude Code oturum kayıtlarından [start, end] aralığındaki tüm token kullanımı (ana sohbet + alt ajanlar).
function tokens(cdir, start, end) {
  const seen = new Set();
  let total = 0, found = false;
  for (const f of walk(cdir)) {
    if (fs.statSync(f).mtimeMs < start) continue;
    for (const line of fs.readFileSync(f, 'utf8').split('\n')) {
      if (!line.includes('"usage"')) continue;
      let e; try { e = JSON.parse(line); } catch { continue; }
      if (e.type !== 'assistant' || !e.message || typeof e.message.usage !== 'object') continue;
      const t = Date.parse(e.timestamp);
      if (!(t >= start && t <= end)) continue;
      const id = (e.message.id || e.uuid || '') + '|' + path.basename(f);
      if (seen.has(id)) continue;
      seen.add(id);
      const u = e.message.usage;
      total += (u.input_tokens || 0) + (u.cache_creation_input_tokens || 0) + (u.cache_read_input_tokens || 0) + (u.output_tokens || 0);
      found = true;
    }
  }
  return found ? total : null;
}

function result([tsv, out, id, title, budget, start, end, tok, source, label, version]) {
  const checks = fs.readFileSync(tsv, 'utf8').split('\n').filter(l => /^(PASS|FAIL)\t/.test(l)).map(l => {
    const [st, w, name] = l.split('\t');
    return { name, weight: Number(w), pass: st === 'PASS' };
  });
  const total = checks.reduce((a, c) => a + c.weight, 0);
  const points = checks.filter(c => c.pass).reduce((a, c) => a + c.weight, 0);
  const t = tok === '' ? null : Number(tok);
  const b = Number(budget) || 0;
  const r = {
    id, title, olaf_version: version, label, date: new Date(Number(end)).toISOString(),
    score: total ? Math.round(points * 100 / total) : 0, points, total, checks,
    tokens: t, token_source: t === null ? null : source, token_budget: b, over_budget: b > 0 && t !== null && t > b,
    seconds: Math.round((Number(end) - Number(start)) / 1000),
  };
  fs.writeFileSync(out, JSON.stringify(r, null, 2) + '\n');
  const fails = checks.filter(c => !c.pass);
  console.log(`${id}: ${r.score}/100` + (t === null ? ', token ölçülemedi' : `, ${t} token`) + `, ${r.seconds} sn`);
  for (const c of fails) console.log(`  ✗ ${c.name} (${c.weight} puan)`);
}

function loadRun(dir) {
  let files = [];
  try { files = fs.readdirSync(dir).filter(f => f.endsWith('.json') && f !== 'summary.json'); } catch { return []; }
  return files.sort().map(f => JSON.parse(fs.readFileSync(path.join(dir, f), 'utf8')));
}

function report(argv) {
  const [resultsDir, run] = argv;
  let maxDrop = 10, maxRise = 30;
  for (let i = 2; i < argv.length; i++) {
    if (argv[i] === '--max-drop') maxDrop = Number(argv[++i]);
    else if (argv[i] === '--max-token-rise') maxRise = Number(argv[++i]);
  }
  const cur = loadRun(path.join(resultsDir, run));
  if (!cur.length) { console.log('Bu çalıştırmada puanlanmış görev yok.'); process.exit(2); }
  // Önceki çalıştırma: bundan önceki, en az bir ortak görevi olan en yeni çalıştırma
  const runs = fs.readdirSync(resultsDir).filter(d => d < run && fs.statSync(path.join(resultsDir, d)).isDirectory()).sort().reverse();
  let prev = [], prevRun = null;
  for (const d of runs) {
    const p = loadRun(path.join(resultsDir, d));
    if (p.some(x => cur.some(c => c.id === x.id))) { prev = p; prevRun = d; break; }
  }
  const byId = Object.fromEntries(prev.map(p => [p.id, p]));
  const rows = cur.map(c => {
    const p = byId[c.id];
    const d = p ? c.score - p.score : null;
    const tp = p && p.tokens && c.tokens !== null ? Math.round((c.tokens - p.tokens) * 100 / p.tokens) : null;
    return { ...c, delta: d, token_pct: tp, quality_regression: d !== null && d < -maxDrop, token_regression: tp !== null && tp > maxRise };
  });
  const avg = Math.round(rows.reduce((a, r) => a + r.score, 0) / rows.length);
  const tokKnown = rows.filter(r => r.tokens !== null);
  const tokSum = tokKnown.length ? tokKnown.reduce((a, r) => a + r.tokens, 0) : null;
  const pad = (s, n) => String(s).padEnd(n);
  const lpad = (s, n) => String(s).padStart(n);
  console.log(`Olaf kalite testi · çalıştırma ${run} · Olaf ${cur[0].olaf_version}` + (cur[0].label ? ` · ${cur[0].label}` : ''));
  if (prevRun) console.log(`Karşılaştırılan: ${prevRun}` + (prev[0].label ? ` (${prev[0].label}, Olaf ${prev[0].olaf_version})` : ` (Olaf ${prev[0].olaf_version})`));
  console.log('');
  console.log(pad('görev', 20) + lpad('puan', 6) + lpad('değişim', 9) + lpad('token', 11) + lpad('token %', 9) + '  durum');
  for (const r of rows) {
    const st = r.quality_regression ? 'KALİTE DÜŞTÜ' : r.token_regression ? 'token arttı' : r.over_budget ? 'bütçe aşıldı' : 'ok';
    console.log(pad(r.id, 20) + lpad(r.score, 6) + lpad(r.delta === null ? '-' : (r.delta > 0 ? '+' : '') + r.delta, 9)
      + lpad(r.tokens === null ? '?' : r.tokens, 11) + lpad(r.token_pct === null ? '-' : (r.token_pct > 0 ? '+' : '') + r.token_pct + '%', 9) + '  ' + st);
  }
  console.log('');
  console.log(`Ortalama puan: ${avg}/100` + (tokSum === null ? ' · token ölçülemedi' : ` · toplam ${tokSum} token`));
  const failed = rows.flatMap(r => r.checks.filter(c => !c.pass).map(c => `  ${r.id}: ${c.name}`));
  if (failed.length) { console.log('Geçmeyen kontroller:'); console.log(failed.join('\n')); }
  const summary = { run, olaf_version: cur[0].olaf_version, label: cur[0].label, compared_with: prevRun, score: avg, tokens: tokSum,
    quality_regression: rows.some(r => r.quality_regression), token_regression: rows.some(r => r.token_regression),
    tasks: rows.map(r => ({ id: r.id, score: r.score, delta: r.delta, tokens: r.tokens, token_pct: r.token_pct })) };
  fs.writeFileSync(path.join(resultsDir, run, 'summary.json'), JSON.stringify(summary, null, 2) + '\n');
  const hist = path.join(resultsDir, 'history.tsv');
  if (!fs.existsSync(hist)) fs.writeFileSync(hist, 'çalıştırma\tolaf\tetiket\tgörev\tpuan\ttoken\n');
  const lines = fs.readFileSync(hist, 'utf8').split('\n').filter(l => l && !l.startsWith(run + '\t'));
  lines.push([run, summary.olaf_version, summary.label || '-', rows.length, avg, tokSum === null ? '?' : tokSum].join('\t'));
  fs.writeFileSync(hist, lines.join('\n') + '\n');
  if (summary.quality_regression) { console.log(`\nSONUÇ: kalite gerilemesi var (bir görevde ${maxDrop} puandan fazla düşüş).`); process.exit(1); }
  if (summary.token_regression) console.log(`\nUYARI: bir görevde token kullanımı %${maxRise}'den fazla arttı.`);
}

if (cmd === 'tokens') { const t = tokens(args[0], Number(args[1]), Number(args[2])); console.log(t === null ? '' : t); }
else if (cmd === 'result') result(args);
else if (cmd === 'report') report(args);
else { console.error('Bilinmeyen komut: ' + cmd); process.exit(2); }
