// API tests: real HTTP against the Express app, with the database replaced by an in-memory fake.
const test = require('node:test');
const assert = require('node:assert/strict');

// ---- in-memory fake of the SQL used by the routes under test ----
let users, members, tasks, projects, messages, nextId;
const fake = {
  async query(sql, p = []) {
    const s = sql.replace(/\s+/g, ' ');
    if (s.startsWith('SELECT id FROM users WHERE id =')) return [users.filter((u) => u.id === p[0]).map((u) => ({ id: u.id }))];
    if (s.startsWith('SELECT id FROM users WHERE email =')) return [users.filter((u) => u.email === p[0]).map((u) => ({ id: u.id }))];
    if (s.startsWith('SELECT id, name, email, password_hash FROM users WHERE email')) return [users.filter((u) => u.email === p[0])];
    if (s.startsWith('SELECT id, name, email FROM users WHERE email')) return [users.filter((u) => u.email === p[0])];
    if (s.startsWith('SELECT id, name, email FROM users WHERE id')) return [users.filter((u) => u.id === p[0])];
    if (s.startsWith('INSERT INTO users')) { const id = nextId++; users.push({ id, name: p[0], email: p[1], password_hash: p[2] }); return [{ insertId: id }]; }
    if (s.startsWith('SELECT role FROM project_members WHERE project_id = ? AND user_id = ?')) return [members.filter((m) => m.project_id === p[0] && m.user_id === p[1])];
    if (s.startsWith('SELECT project_id, role FROM project_members WHERE user_id')) return [members.filter((m) => m.user_id === p[0])];
    if (s.startsWith('SELECT * FROM tasks WHERE id')) return [tasks.filter((t) => t.id === p[0])];
    if (s.startsWith('SELECT t.*, p.name AS project_name') && s.includes('WHERE t.id = ?')) return [tasks.filter((t) => t.id === p[0]).map((t) => ({ ...t, project_name: 'P', created_by_name: 'x', assignee_name: 'y' }))];
    if (s.startsWith('INSERT INTO tasks')) {
      const id = nextId++;
      tasks.push({ id, title: p[0], description: p[1], status: p[2], priority: p[3], category: p[4], start_date: p[5], due_date: p[6], project_id: p[7], created_by: p[8], assignee_id: p[9], created_at: '2026-01-01 10:00:00' });
      return [{ insertId: id }];
    }
    if (s.startsWith('UPDATE tasks SET status = ? WHERE id = ?')) { tasks.find((t) => t.id === p[1]).status = p[0]; return [{ affectedRows: 1 }]; }
    if (s.startsWith('UPDATE tasks SET')) return [{ affectedRows: 1 }];
    if (s.startsWith('DELETE FROM tasks')) { tasks = tasks.filter((t) => t.id !== p[0]); return [{ affectedRows: 1 }]; }
    if (s.startsWith('SELECT p.*, u.name AS owner_name') && s.includes('WHERE p.id = ?')) {
      const pr = projects.find((x) => x.id === p[1]); const m = members.find((x) => x.project_id === p[1] && x.user_id === p[0]);
      return [pr && m ? [{ ...pr, owner_name: 'o', my_role: m.role, member_count: 2, task_count: 0, done_count: 0, eff_due: null }] : []];
    }
    if (s.startsWith('SELECT * FROM checklist_items WHERE task_id')) return [[]];
    if (s.startsWith('UPDATE projects SET')) return [{ affectedRows: 1 }];
    if (s.startsWith('INSERT INTO messages')) { messages.push({ id: nextId, project_id: p[0] }); return [{ insertId: nextId++ }]; }
    if (s.startsWith('UPDATE project_members SET last_read_message_id')) return [{ affectedRows: 1 }];
    if (s.startsWith('SELECT m.*, u.name AS sender_name') && s.includes('WHERE m.id = ?')) return [[{ id: p[0], project_id: 10, project_name: 'P', sender_id: 1, sender_name: 'E', body: 'hi', created_at: '2026-01-01 10:00:00' }]];
    throw new Error(`fake db: unhandled SQL: ${s.slice(0, 90)}`);
  },
};
const dbPath = require.resolve('../src/db');
require.cache[dbPath] = { id: dbPath, filename: dbPath, loaded: true, exports: { getPool: () => fake, initDb: async () => {} } };

const config = require('../src/config');
const { signToken, hashPassword } = require('../src/crypto');
const { createApp } = require('../src/app');

let server, base;
const tokenFor = (id) => signToken({ sub: id }, config.jwtSecret, 3600);
const api = async (method, path, { token, body } = {}) => {
  const r = await fetch(base + path, {
    method,
    headers: { 'content-type': 'application/json', ...(token ? { authorization: `Bearer ${token}` } : {}) },
    body: body === undefined ? undefined : JSON.stringify(body),
  });
  return { status: r.status, body: r.status === 204 ? null : await r.json() };
};

// Users: 1 = Emma (owner of project 10), 2 = Olivia (member of 10), 3 = Lucas (not in project 10)
test.before(async () => {
  server = await new Promise((resolve) => { const s = createApp({ authMax: 1000 }).listen(0, '127.0.0.1', () => resolve(s)); });
  base = `http://127.0.0.1:${server.address().port}`;
});
test.after(() => server.close());

test.beforeEach(async () => {
  const hash = await hashPassword('Correct-horse1');
  users = [1, 2, 3].map((id) => ({ id, name: `User ${id}`, email: `u${id}@example.com`, password_hash: hash }));
  projects = [{ id: 10, name: 'P', description: '', owner_id: 1 }];
  members = [{ project_id: 10, user_id: 1, role: 'owner' }, { project_id: 10, user_id: 2, role: 'member' }];
  // 100: created by Emma in project 10, assigned to Olivia.  101: Emma's private task.
  tasks = [
    { id: 100, title: 'T', status: 'To do', priority: 'Low', category: 'Design', start_date: '2026-03-10', due_date: '2026-03-20', project_id: 10, created_by: 1, assignee_id: 2, created_at: '2026-01-01 10:00:00' },
    { id: 101, title: 'Private', status: 'To do', priority: 'Low', category: 'Design', start_date: '2026-03-10', due_date: '2026-03-20', project_id: null, created_by: 1, assignee_id: 1, created_at: '2026-01-01 10:00:00' },
  ];
  messages = [];
  nextId = 500;
});

// ---------------- authentication ----------------
test('protected routes answer 401 without a token or with a bad one', async () => {
  for (const path of ['/api/tasks', '/api/projects', '/api/messages', '/api/notifications', '/api/auth/me']) {
    assert.equal((await api('GET', path)).status, 401, path);
    assert.equal((await api('GET', path, { token: 'garbage' })).status, 401, path);
  }
  const deleted = signToken({ sub: 999 }, config.jwtSecret, 3600); // valid signature, user no longer exists
  assert.equal((await api('GET', '/api/tasks', { token: deleted })).status, 401);
});

test('health and meta are public', async () => {
  assert.equal((await api('GET', '/api/meta')).body.categories.length, 3);
});

test('register: validates input, rejects duplicates, returns a working token', async () => {
  assert.equal((await api('POST', '/api/auth/register', { body: { name: 'A', email: 'bad', password: '12345678' } })).status, 400);
  assert.equal((await api('POST', '/api/auth/register', { body: { name: 'Ann Lee', email: 'ann@example.com', password: 'short' } })).status, 400);
  assert.equal((await api('POST', '/api/auth/register', { body: { name: 'Ann Lee', email: 'u1@example.com', password: 'longenough1' } })).status, 409);
  const ok = await api('POST', '/api/auth/register', { body: { name: 'Ann Lee', email: ' Ann@Example.com ', password: 'longenough1' } });
  assert.equal(ok.status, 201);
  assert.equal(ok.body.user.email, 'ann@example.com');
  assert.equal(ok.body.user.password_hash, undefined);
  assert.equal((await api('GET', '/api/auth/me', { token: ok.body.token })).body.name, 'Ann Lee');
});

test('login: wrong password and unknown email give the same 401; right one works', async () => {
  const bad = await api('POST', '/api/auth/login', { body: { email: 'u1@example.com', password: 'nope-nope' } });
  const unknown = await api('POST', '/api/auth/login', { body: { email: 'ghost@example.com', password: 'nope-nope' } });
  assert.equal(bad.status, 401);
  assert.deepEqual(unknown.body, bad.body);
  const ok = await api('POST', '/api/auth/login', { body: { email: 'U1@example.com', password: 'Correct-horse1' } });
  assert.equal(ok.status, 200);
  assert.equal(ok.body.user.id, 1);
  assert.ok(ok.body.token.split('.').length === 3);
});

test('login is rate limited', async () => {
  const strict = await new Promise((resolve) => { const s = createApp({ authMax: 3 }).listen(0, '127.0.0.1', () => resolve(s)); });
  const url = `http://127.0.0.1:${strict.address().port}/api/auth/login`;
  const statuses = [];
  for (let i = 0; i < 5; i++) {
    const r = await fetch(url, { method: 'POST', headers: { 'content-type': 'application/json' }, body: JSON.stringify({ email: 'u1@example.com', password: 'wrong-wrong' }) });
    statuses.push(r.status);
  }
  strict.close();
  assert.deepEqual(statuses, [401, 401, 401, 429, 429]);
});

// ---------------- task authorization ----------------
test('a stranger cannot see, change or delete a task (404, not 403: its existence is not revealed)', async () => {
  const t = tokenFor(3);
  assert.equal((await api('GET', '/api/tasks/100', { token: t })).status, 404);
  assert.equal((await api('PATCH', '/api/tasks/100', { token: t, body: { status: 'Completed' } })).status, 404);
  assert.equal((await api('DELETE', '/api/tasks/100', { token: t })).status, 404);
  assert.equal((await api('POST', '/api/tasks/100/checklist', { token: t, body: { text: 'x' } })).status, 404);
  assert.equal(tasks.length, 2);
});

test('private tasks are visible to their creator only', async () => {
  assert.equal((await api('GET', '/api/tasks/101', { token: tokenFor(1) })).status, 200);
  assert.equal((await api('GET', '/api/tasks/101', { token: tokenFor(2) })).status, 404);
});

test('the assignee can change the status but cannot edit or delete the task', async () => {
  const t = tokenFor(2); // Olivia: member and assignee of task 100
  assert.equal((await api('PATCH', '/api/tasks/100', { token: t, body: { status: 'In progress' } })).status, 200);
  assert.equal(tasks.find((x) => x.id === 100).status, 'In progress');
  assert.equal((await api('PATCH', '/api/tasks/100', { token: t, body: { title: 'Renamed' } })).status, 403);
  assert.equal((await api('PUT', '/api/tasks/100', { token: t, body: { title: 'T', status: 'To do', priority: 'Low', category: 'Design', startDate: '2026-03-10', dueDate: '2026-03-20' } })).status, 403);
  assert.equal((await api('DELETE', '/api/tasks/100', { token: t })).status, 403);
  assert.equal(tasks.length, 2);
});

test('a project member who is neither creator nor assignee can see the task but not change it', async () => {
  tasks.find((x) => x.id === 100).assignee_id = 1;
  const t = tokenFor(2);
  assert.equal((await api('GET', '/api/tasks/100', { token: t })).status, 200);
  assert.equal((await api('PATCH', '/api/tasks/100', { token: t, body: { status: 'Completed' } })).status, 403);
  assert.equal((await api('POST', '/api/tasks/100/checklist', { token: t, body: { text: 'x' } })).status, 403);
});

test('the creator can edit and delete', async () => {
  const t = tokenFor(1);
  assert.equal((await api('PATCH', '/api/tasks/100', { token: t, body: { title: 'Renamed' } })).status, 200);
  assert.equal((await api('DELETE', '/api/tasks/100', { token: t })).status, 204);
  assert.equal(tasks.length, 1);
});

test('task validation: due before start, PUT without full body, unknown category', async () => {
  const t = tokenFor(1);
  assert.equal((await api('PATCH', '/api/tasks/100', { token: t, body: { dueDate: '2026-03-01' } })).status, 400);
  assert.equal((await api('PUT', '/api/tasks/100', { token: t, body: { title: 'Only a title' } })).status, 400);
  assert.equal((await api('POST', '/api/tasks', { token: t, body: { title: 'X', category: 'Cooking' } })).status, 400);
  assert.equal((await api('POST', '/api/tasks', { token: t, body: { title: 'X', startDate: '2026-05-02', dueDate: '2026-05-01' } })).status, 400);
});

test('creating tasks: project membership and assignee rules', async () => {
  const lucas = tokenFor(3);
  assert.equal((await api('POST', '/api/tasks', { token: lucas, body: { title: 'X', projectId: 10 } })).status, 403);
  const emma = tokenFor(1);
  assert.equal((await api('POST', '/api/tasks', { token: emma, body: { title: 'X', projectId: 10, assigneeId: 3 } })).status, 400);
  assert.equal((await api('POST', '/api/tasks', { token: emma, body: { title: 'X', assigneeId: 2 } })).status, 400);
  const ok = await api('POST', '/api/tasks', { token: emma, body: { title: 'X', projectId: 10, assigneeId: 2 } });
  assert.equal(ok.status, 201);
  assert.equal(tasks.at(-1).created_by, 1); // creator comes from the token, never from the body
  const mine = await api('POST', '/api/tasks', { token: emma, body: { title: 'Y', createdBy: 3 } });
  assert.equal(tasks.at(-1).created_by, 1);
  assert.equal(tasks.at(-1).assignee_id, 1); // defaults to the creator
  assert.equal(mine.status, 201);
});

// ---------------- projects ----------------
test('projects: strangers get 404, members cannot edit, owner can', async () => {
  assert.equal((await api('GET', '/api/projects/10', { token: tokenFor(3) })).status, 404);
  assert.equal((await api('GET', '/api/projects/10', { token: tokenFor(2) })).body.myRole, 'member');
  assert.equal((await api('PATCH', '/api/projects/10', { token: tokenFor(2), body: { name: 'Hacked' } })).status, 403);
  assert.equal((await api('DELETE', '/api/projects/10', { token: tokenFor(2) })).status, 403);
  assert.equal((await api('PATCH', '/api/projects/10', { token: tokenFor(1), body: { name: 'New name' } })).status, 200);
  assert.equal((await api('PUT', '/api/projects/10', { token: tokenFor(1), body: { name: 'Only name' } })).status, 400);
});

test('members: only the owner invites; unknown email 404; owner cannot be removed', async () => {
  assert.equal((await api('POST', '/api/projects/10/members', { token: tokenFor(2), body: { email: 'u3@example.com' } })).status, 403);
  assert.equal((await api('POST', '/api/projects/10/members', { token: tokenFor(1), body: { email: 'ghost@example.com' } })).status, 404);
  assert.equal((await api('DELETE', '/api/projects/10/members/1', { token: tokenFor(1) })).status, 400);
  assert.equal((await api('DELETE', '/api/projects/10/members/1', { token: tokenFor(2) })).status, 403);
});

// ---------------- messages ----------------
test('messages: only project members can read or write', async () => {
  assert.equal((await api('POST', '/api/messages', { token: tokenFor(3), body: { projectId: 10, text: 'hi' } })).status, 403);
  assert.equal((await api('GET', '/api/messages?projectId=10', { token: tokenFor(3) })).status, 403);
  assert.equal((await api('POST', '/api/messages', { token: tokenFor(2), body: { projectId: 10, text: 'hi' } })).status, 201);
  assert.equal((await api('POST', '/api/messages', { token: tokenFor(2), body: { projectId: 10, text: '   ' } })).status, 400);
});

test('security headers are present and unknown routes are 404', async () => {
  const r = await fetch(base + '/api/meta');
  assert.equal(r.headers.get('x-content-type-options'), 'nosniff');
  assert.equal(r.headers.get('x-powered-by'), null);
  assert.equal((await api('GET', '/api/nope')).status, 404);
});
