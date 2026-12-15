const test = require('node:test');
const assert = require('node:assert');
const { TodoStore } = require('../src/store');

test('add / toggle / remove', () => {
  const s = new TodoStore(null);
  const t = s.add('  süt al ');
  assert.strictEqual(t.title, 'süt al');
  assert.strictEqual(s.toggle(t.id).done, true);
  assert.strictEqual(s.remove(t.id), true);
  assert.strictEqual(s.list().length, 0);
});
test('empty title rejected', () => {
  assert.throws(() => new TodoStore(null).add('  '));
});

const T = '2026-06-15';
test('dueDate valid is stored', () => {
  const s = new TodoStore(null);
  assert.strictEqual(s.add('a', '2026-12-31').dueDate, '2026-12-31');
});
for (const bad of ['2026-02-30', 'yarın', '2026-13-01', '2026-1-1', 5]) {
  test('invalid dueDate rejected: ' + bad, () => {
    assert.throws(() => new TodoStore(null).add('a', bad), /invalid dueDate/);
  });
}
test('empty/undefined dueDate -> null', () => {
  const s = new TodoStore(null);
  assert.strictEqual(s.add('a', '').dueDate, null);
  assert.strictEqual(s.add('b').dueDate, null);
});
test('list filters with fixed today', () => {
  const s = new TodoStore(null);
  const past = s.add('past', '2026-06-14');
  const fut = s.add('fut', '2026-06-16');
  const none = s.add('none');
  const doneOld = s.add('doneOld', '2026-01-01'); s.toggle(doneOld.id);
  const ids = f => s.list(f, T).map(t => t.id).sort();
  assert.deepStrictEqual(ids('overdue'), [past.id]);
  assert.deepStrictEqual(ids('active'), [past.id, fut.id, none.id].sort());
  assert.deepStrictEqual(ids('done'), [doneOld.id]);
  assert.strictEqual(s.list('all', T).length, 4);
  assert.strictEqual(s.list(undefined, T).length, 4);
  assert.strictEqual(s.list('all', T).find(t => t.id === doneOld.id).overdue, false);
});
test('unknown filter throws', () => {
  assert.throws(() => new TodoStore(null).list('xyz'), /unknown filter/);
});
test('legacy record without dueDate -> null, not overdue', () => {
  const s = new TodoStore(null);
  s.todos.push({ id: 'old', title: 'eski', done: false, createdAt: 'x' });
  const [t] = s.list('all', T);
  assert.strictEqual(t.dueDate, null);
  assert.strictEqual(t.overdue, false);
  assert.strictEqual(s.list('overdue', T).length, 0);
});
test('due today is not overdue (regression)', () => {
  const s = new TodoStore(null);
  s.add('today', T);
  assert.strictEqual(s.list('all', T)[0].overdue, false);
});
