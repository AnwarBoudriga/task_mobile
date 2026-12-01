const express = require('express');
const { getPool } = require('../db');
const { requireAuth } = require('../auth');
const { projectRole } = require('../access');
const { parseId, EMAIL_RE } = require('../util');
const { validateProject } = require('../validators');

const router = express.Router();
router.use(requireAuth);

// Only projects the user belongs to are visible (pm = the user's own membership row)
const PROJECT_SELECT = `SELECT p.*, u.name AS owner_name, pm.role AS my_role,
    (SELECT COUNT(*) FROM project_members x WHERE x.project_id = p.id) AS member_count,
    (SELECT COUNT(*) FROM tasks t WHERE t.project_id = p.id) AS task_count,
    (SELECT COUNT(*) FROM tasks t WHERE t.project_id = p.id AND t.status = 'Completed') AS done_count,
    COALESCE(p.due_date, (SELECT MAX(t.due_date) FROM tasks t WHERE t.project_id = p.id)) AS eff_due
  FROM projects p
  JOIN users u ON u.id = p.owner_id
  JOIN project_members pm ON pm.project_id = p.id AND pm.user_id = ?`;

const toProject = (r) => ({
  id: r.id,
  name: r.name,
  description: r.description || '',
  ownerId: r.owner_id,
  ownerName: r.owner_name,
  isMine: r.my_role === 'owner',
  myRole: r.my_role,
  memberCount: Number(r.member_count),
  dueDate: r.eff_due,
  taskCount: Number(r.task_count),
  doneCount: Number(r.done_count),
  progress: Number(r.task_count) ? Math.round((Number(r.done_count) * 100) / Number(r.task_count)) : 0,
});

async function findProject(id, me) {
  const [rows] = await getPool().query(`${PROJECT_SELECT} WHERE p.id = ?`, [me, id]);
  return rows[0];
}

// Resolves :id; answers 404 for unknown projects AND for projects the user does not belong to
async function guard(req, res, { owner = false } = {}) {
  const id = parseId(req.params.id);
  const role = id && (await projectRole(req.userId, id));
  if (!role) { res.status(404).json({ error: 'Project not found' }); return null; }
  if (owner && role !== 'owner') { res.status(403).json({ error: 'Only the project owner can do this' }); return null; }
  return id;
}

// GET /api/projects?scope=mine|received|all   (received = projects you were invited to)
router.get('/', async (req, res, next) => {
  try {
    const scope = req.query.scope || 'all';
    const where = scope === 'mine' ? "WHERE pm.role = 'owner'" : scope === 'received' ? "WHERE pm.role <> 'owner'" : '';
    const [rows] = await getPool().query(`${PROJECT_SELECT} ${where} ORDER BY p.created_at, p.id`, [req.userId]);
    res.json(rows.map(toProject));
  } catch (e) { next(e); }
});

router.get('/:id', async (req, res, next) => {
  try {
    const id = await guard(req, res);
    if (id) res.json(toProject(await findProject(id, req.userId)));
  } catch (e) { next(e); }
});

router.post('/', async (req, res, next) => {
  const b = req.body || {};
  const err = validateProject(b);
  if (err) return res.status(400).json({ error: err });
  let conn;
  try {
    conn = await getPool().getConnection();
    await conn.beginTransaction();
    const [r] = await conn.query('INSERT INTO projects (name, description, owner_id, due_date) VALUES (?, ?, ?, ?)',
      [b.name.trim(), b.description || '', req.userId, b.dueDate || null]);
    await conn.query("INSERT INTO project_members (project_id, user_id, role) VALUES (?, ?, 'owner')", [r.insertId, req.userId]);
    await conn.commit();
    res.status(201).json(toProject(await findProject(r.insertId, req.userId)));
  } catch (e) {
    if (conn) await conn.rollback();
    next(e);
  } finally {
    if (conn) conn.release();
  }
});

// PUT replaces name/description/dueDate (all required), PATCH changes only what is sent. Owner only.
function updater(full) {
  return async (req, res, next) => {
    try {
      const id = await guard(req, res, { owner: true });
      if (!id) return;
      const b = { ...(req.body || {}) };
      if (full) b.description = b.description ?? '';
      const err = validateProject(b, { partial: !full, requireAll: full });
      if (err) return res.status(400).json({ error: err });
      const sets = [];
      const params = [];
      if (b.name !== undefined) { sets.push('name = ?'); params.push(b.name.trim()); }
      if (b.description !== undefined) { sets.push('description = ?'); params.push(b.description || ''); }
      if (b.dueDate !== undefined) { sets.push('due_date = ?'); params.push(b.dueDate); }
      if (!sets.length) return res.status(400).json({ error: 'nothing to update' });
      await getPool().query(`UPDATE projects SET ${sets.join(', ')} WHERE id = ?`, [...params, id]);
      res.json(toProject(await findProject(id, req.userId)));
    } catch (e) { next(e); }
  };
}
router.put('/:id', updater(true));
router.patch('/:id', updater(false));

router.delete('/:id', async (req, res, next) => {
  try {
    const id = await guard(req, res, { owner: true });
    if (!id) return;
    await getPool().query('DELETE FROM projects WHERE id = ?', [id]); // its tasks stay, without a project
    res.status(204).end();
  } catch (e) { next(e); }
});

// ---------- members ----------
const toMember = (r) => ({ id: r.id, name: r.name, email: r.email, role: r.role });

router.get('/:id/members', async (req, res, next) => {
  try {
    const id = await guard(req, res);
    if (!id) return;
    const [rows] = await getPool().query(
      `SELECT u.id, u.name, u.email, pm.role FROM project_members pm JOIN users u ON u.id = pm.user_id
       WHERE pm.project_id = ? ORDER BY pm.role = 'owner' DESC, u.name`, [id]);
    res.json(rows.map(toMember));
  } catch (e) { next(e); }
});

// Invite an existing user by email. Owner only.
router.post('/:id/members', async (req, res, next) => {
  try {
    const id = await guard(req, res, { owner: true });
    if (!id) return;
    const email = typeof (req.body || {}).email === 'string' ? req.body.email.trim().toLowerCase() : '';
    if (!EMAIL_RE.test(email)) return res.status(400).json({ error: 'a valid email is required' });
    const [users] = await getPool().query('SELECT id, name, email FROM users WHERE email = ?', [email]);
    if (!users.length) return res.status(404).json({ error: 'No user with this email' });
    const [r] = await getPool().query("INSERT IGNORE INTO project_members (project_id, user_id, role) VALUES (?, ?, 'member')", [id, users[0].id]);
    if (!r.affectedRows) return res.status(409).json({ error: 'This user is already a member' });
    res.status(201).json(toMember({ ...users[0], role: 'member' }));
  } catch (e) { next(e); }
});

// The owner removes a member, or a member leaves (userId = their own id). The owner cannot be removed.
router.delete('/:id/members/:userId', async (req, res, next) => {
  try {
    const id = await guard(req, res);
    if (!id) return;
    const userId = parseId(req.params.userId);
    const myRole = await projectRole(req.userId, id);
    if (!userId || (userId !== req.userId && myRole !== 'owner')) return res.status(403).json({ error: 'Only the project owner can remove other members' });
    const target = await projectRole(userId, id);
    if (!target) return res.status(404).json({ error: 'Member not found' });
    if (target === 'owner') return res.status(400).json({ error: 'The owner cannot be removed from the project' });
    await getPool().query('DELETE FROM project_members WHERE project_id = ? AND user_id = ?', [id, userId]);
    await getPool().query('UPDATE tasks SET assignee_id = NULL WHERE project_id = ? AND assignee_id = ?', [id, userId]);
    res.status(204).end();
  } catch (e) { next(e); }
});

module.exports = router;
