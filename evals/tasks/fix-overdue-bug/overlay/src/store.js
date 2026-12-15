const fs = require('fs');
const path = require('path');

const FILTERS = ['all', 'active', 'done', 'overdue'];
function localToday() {
  const d = new Date();
  return d.getFullYear() + '-' + String(d.getMonth() + 1).padStart(2, '0') + '-' + String(d.getDate()).padStart(2, '0');
}
function validDate(s) {
  const m = typeof s === 'string' && s.match(/^(\d{4})-(\d{2})-(\d{2})$/);
  if (!m) return false;
  const d = new Date(Date.UTC(+m[1], +m[2] - 1, +m[3]));
  return d.getUTCFullYear() === +m[1] && d.getUTCMonth() === +m[2] - 1 && d.getUTCDate() === +m[3];
}
function isOverdue(t, today) { return !t.done && !!t.dueDate && t.dueDate <= today; }

class TodoStore {
  constructor(file) {
    this.file = file;
    this.todos = file && fs.existsSync(file) ? JSON.parse(fs.readFileSync(file, 'utf8')) : [];
  }
  save() { if (this.file) fs.writeFileSync(this.file, JSON.stringify(this.todos, null, 2)); }
  list(filter = 'all', today = localToday()) {
    if (!FILTERS.includes(filter)) throw new Error('unknown filter');
    const all = this.todos.map(t => ({ ...t, dueDate: t.dueDate || null, overdue: isOverdue(t, today) }));
    if (filter === 'active') return all.filter(t => !t.done);
    if (filter === 'done') return all.filter(t => t.done);
    if (filter === 'overdue') return all.filter(t => t.overdue);
    return all;
  }
  add(title, dueDate) {
    if (!title || !String(title).trim()) throw new Error('title required');
    if (dueDate === undefined || dueDate === '') dueDate = null;
    if (dueDate !== null && !validDate(dueDate)) throw new Error('invalid dueDate');
    const todo = { id: Date.now().toString(36) + Math.random().toString(36).slice(2, 6), title: String(title).trim(), done: false, dueDate, createdAt: new Date().toISOString() };
    this.todos.push(todo); this.save(); return todo;
  }
  toggle(id) {
    const t = this.todos.find(x => x.id === id); if (!t) return null;
    t.done = !t.done; this.save(); return t;
  }
  remove(id) {
    const n = this.todos.length; this.todos = this.todos.filter(x => x.id !== id); this.save();
    return this.todos.length !== n;
  }
}
module.exports = { TodoStore };
