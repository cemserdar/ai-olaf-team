// @ts-check
// Projedeki .olaf/ klasörünü okur: ajanlar, ayarlar, görev panosu, bütçe.
// Yalnızca okur; hiçbir dosyaya yazmaz. Bağımlılık yok (Node yerleşik modülleri).
import fs from 'node:fs';
import path from 'node:path';

/** start klasöründen yukarı doğru .olaf/ içeren proje kökünü bulur. */
export function findRoot(start) {
  let d = path.resolve(start);
  for (;;) {
    if (fs.existsSync(path.join(d, '.olaf', 'OLAF.md')) || fs.existsSync(path.join(d, '.olaf', 'config'))) return d;
    const up = path.dirname(d);
    if (up === d) return null;
    d = up;
  }
}

function read(file) {
  try { return fs.readFileSync(file, 'utf8').replace(/^\uFEFF/, ''); } catch { return ''; }
}

/** .olaf/config: anahtar=değer satırları. */
export function readConfig(root) {
  /** @type {Record<string,string>} */
  const cfg = {};
  for (const line of read(path.join(root, '.olaf', 'config')).split(/\r?\n/)) {
    const m = /^\s*([A-Za-z0-9_.-]+)\s*=(.*)$/.exec(line);
    if (m) cfg[m[1]] = m[2].trim();
  }
  return cfg;
}

/** .olaf/agents.tsv kataloğu; config'teki agents= listesine göre süzülür. */
export function readAgents(root, cfg = readConfig(root)) {
  const selected = (cfg.agents || '').split(',').map(s => s.trim()).filter(Boolean);
  const out = [];
  for (const line of read(path.join(root, '.olaf', 'agents.tsv')).split(/\r?\n/)) {
    if (!line.trim() || line.startsWith('#')) continue;
    const [key, no, tier, role, when] = line.split('\t');
    if (!key || !no) continue;
    if (selected.length && !selected.includes(key)) continue;
    const base = path.join(root, '.olaf', 'base-agents', `${no}-${key}-agent.md`);
    out.push({
      key, no, tier: cfg[`model.${key}`] || tier || '', role: role || '', when: when || '',
      claudeAgent: fs.existsSync(path.join(root, '.claude', 'agents', `olaf-${key}.md`)),
      baseFile: fs.existsSync(base) ? base : null,
    });
  }
  return out;
}

/** "## KEY: <ad>" bölümünün gövdesi (bir sonraki "## " başlığına kadar). */
export function section(md, key) {
  const lines = md.split(/\r?\n/);
  const i = lines.findIndex(l => l.trim() === `## KEY: ${key}`);
  if (i < 0) return '';
  const body = [];
  for (const l of lines.slice(i + 1)) { if (/^##\s/.test(l)) break; body.push(l); }
  return body.join('\n').trim();
}

/** active-sprint.md içindeki task-board tablosu. */
export function readBoard(root) {
  const md = read(path.join(root, '.olaf', 'memory', 'active-sprint.md'));
  const rows = [];
  for (const line of section(md, 'task-board').split('\n')) {
    if (!line.trim().startsWith('|')) continue;
    const cells = line.trim().replace(/^\||\|$/g, '').split('|').map(c => c.trim());
    if (cells.length < 7 || /^:?-+/.test(cells[0]) || cells[1] === 'Görev ID') continue;
    const strip = s => s.replace(/[`@]/g, '');
    rows.push({ lane: cells[0], id: strip(cells[1]), desc: cells[2], agent: strip(cells[3]), deps: cells[4], mode: cells[5], status: cells[6], output: cells[7] || '' });
  }
  const goal = section(md, 'sprint-goal').split('\n').find(l => l.trim()) || '';
  const title = (md.split(/\r?\n/).find(l => l.startsWith('# ')) || '').replace(/^#\s*/, '');
  return { title, goal, rows };
}

/** .olaf/version: "version=2.7.0" satırı (eski kurulumlarda yalnızca numara). */
export function readVersion(root) {
  const txt = read(path.join(root, '.olaf', 'version'));
  const m = /^version=(.+)$/m.exec(txt);
  return (m ? m[1] : txt.split(/\r?\n/)[0] || '').trim() || null;
}

export function readState(root) {
  const cfg = readConfig(root);
  const limit = /^\d+$/.test(cfg['budget.limit'] || '') ? Number(cfg['budget.limit']) : 100000;
  const warn = /^\d+$/.test(cfg['budget.warn'] || '') ? Number(cfg['budget.warn']) : 80;
  return {
    root,
    project: path.basename(root),
    version: readVersion(root),
    ide: cfg.ide || '',
    profile: cfg.profile || '',
    stack: cfg.stack || '',
    agents: readAgents(root, cfg),
    board: readBoard(root),
    budget: { limit, warnPct: warn },
    handover: fs.existsSync(path.join(root, '.olaf', 'memory', 'handover.md')),
    claudeBridge: /AI OLAF TEAM/.test(read(path.join(root, 'CLAUDE.md')) + read(path.join(root, 'CLAUDE.local.md'))),
  };
}
