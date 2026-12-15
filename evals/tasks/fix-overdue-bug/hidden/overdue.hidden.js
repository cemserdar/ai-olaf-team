// Gizli testler: ajan bu dosyayı görmez.
const test = require('node:test');
const assert = require('node:assert');
const { TodoStore } = require('../../src/store');

const T = '2026-03-10';
test('bugün son günü olan iş gecikmiş değil', () => {
  const s = new TodoStore(null);
  s.add('bugun', T);
  assert.strictEqual(s.list('all', T)[0].overdue, false);
  assert.strictEqual(s.list('overdue', T).length, 0);
});
test('dünün işi gecikmiş, yarının işi değil, biten iş değil', () => {
  const s = new TodoStore(null);
  const d = s.add('dun', '2026-03-09');
  s.add('yarin', '2026-03-11');
  const b = s.add('bitti', '2026-03-01'); s.toggle(b.id);
  assert.deepStrictEqual(s.list('overdue', T).map(t => t.id), [d.id]);
});
test('ay ve yıl geçişleri', () => {
  const s = new TodoStore(null);
  s.add('a', '2025-12-31'); s.add('b', '2026-02-28');
  assert.strictEqual(s.list('overdue', '2026-01-01').length, 1);
  assert.strictEqual(s.list('overdue', '2026-02-28').length, 1);
});
