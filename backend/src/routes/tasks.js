const express = require('express');
const { getPool } = require('../db');
const { requireAuth } = require('../auth');
const { rolesOf, projectRole, permsFor, taskAccess } = require('../access');
const { localDate, DATE_RE, toIso, parseId } = require('../util');
const { validateTask } = require('../validators');

const router = express.Router();
router.use(requireAuth);

const TASK_SELECT = `SELECT t.*, p.name AS project_name, u.name AS created_by_name, a.name AS assignee_name
  FROM tasks t
  LEFT JOIN projects p ON p.id = t.project_id
  LEFT JOIN users u ON u.id = t.created_by
  LEFT JOIN users a ON a.id = t.assignee_id`;

// Tasks the user may see: created by them, assigned to them, or inside a project they belong to
const VISIBLE = `(t.created_by = ? OR t.assignee_id = ? OR t.project_id IN (SELECT project_id FROM project_members WHERE user_id = ?))`;

const toTask = (r, me, roles) => {
  const perms = permsFor(r, me, r.project_id ? roles.get(r.project_id) || null : null);
  return {
    id: r.id,
    title: r.title,
    desc: r.description || '',
    status: r.status,
    priority: r.priority,
    category: r.category,
    startDate: r.start_date,
    dueDate: r.due_date,
    createdAt: toIso(r.created_at),
    projectId: r.project_id,
    projectName: r.project_name,
    createdByName: r.created_by_name,
    assigneeId: r.assignee_id,
    assigneeName: r.assignee_name,
    canManage: perms.manage,
    canContribute: perms.contribute,
  };
};
const toItem = (r) => ({ id: r.id, taskId: r.task_id, text: r.label, done: !!r.done });

async function loadTask(id, me) {
  const [rows] = await getPool().query(`${TASK_SELECT} WHERE t.id = ?`, [id]);
  return rows[0] ? toTask(rows[0], me, await rolesOf(me)) : null;
}

// The project must exist and the user must belong to it; the assignee must belong too (or be the user when there is no project)
async function checkPlacement(me, projectId, assigneeId) {
  if (projectId != null) {
    if (!(await projectRole(me, projectId))) return { status: 403, error: 'You are not a member of this project' };
    if (assigneeId != null && !(await projectRole(assigneeId, projectId))) return { status: 400, error: 'The assignee is not a member of this project' };
  } else if (assigneeId != null && assigneeId !== me) {
    return { status: 400, error: 'Tasks without a project can only be assigned to yourself' };
  }
  return null;
}

// GET /api/tasks?status=&q=&projectId=&assigneeId=&from=&to=
router.get('/', async (req, res, next) => {
  try {
    const me = req.userId;
    const where = [VISIBLE];
    const params = [me, me, me];
    const { status, q, projectId, assigneeId, from, to } = req.query;
    if (status) { where.push('t.status = ?'); params.push(status); }
    if (q) { where.push('t.title LIKE ?'); params.push(`%${q}%`); }
    if (projectId) { const id = parseId(projectId); if (!id) return res.status(400).json({ error: 'projectId must be a number' }); where.push('t.project_id = ?'); params.push(id); }
    if (assigneeId) { const id = assigneeId === 'me' ? me : parseId(assigneeId); if (!id) return res.status(400).json({ error: 'assigneeId must be a number or "me"' }); where.push('t.assignee_id = ?'); params.push(id); }
    if (from) { if (!DATE_RE.test(from)) return res.status(400).json({ error: 'from must be YYYY-MM-DD' }); where.push('t.due_date >= ?'); params.push(from); }
    if (to) { if (!DATE_RE.test(to)) return res.status(400).json({ error: 'to must be YYYY-MM-DD' }); where.push('t.due_date <= ?'); params.push(to); }
    const [rows] = await getPool().query(`${TASK_SELECT} WHERE ${where.join(' AND ')} ORDER BY t.created_at DESC, t.id DESC`, params);
    const roles = await rolesOf(me);
    res.json(rows.map((r) => toTask(r, me, roles)));
  } catch (e) { next(e); }
});

router.get('/:id', async (req, res, next) => {
  try {
    const id = parseId(req.params.id);
    const access = id && (await taskAccess(req.userId, id));
    if (!access) return res.status(404).json({ error: 'Task not found' });
    const task = await loadTask(id, req.userId);
    const [items] = await getPool().query('SELECT * FROM checklist_items WHERE task_id = ? ORDER BY id', [id]);
    res.json({ ...task, checklist: items.map(toItem) });
  } catch (e) { next(e); }
});

router.post('/', async (req, res, next) => {
  try {
    const me = req.userId;
    const b = req.body || {};
    const err = validateTask(b);
    if (err) return res.status(400).json({ error: err });
    const projectId = b.projectId ?? null;
    const assigneeId = b.assigneeId === undefined ? me : b.assigneeId;
    const bad = await checkPlacement(me, projectId, assigneeId);
    if (bad) return res.status(bad.status).json({ error: bad.error });
    const [r] = await getPool().query(
      `INSERT INTO tasks (title, description, status, priority, category, start_date, due_date, project_id, created_by, assignee_id)
       VALUES (?, ?, ?, ?, ?, ?, ?, ?, ?, ?)`,
      [b.title.trim(), b.desc || '', b.status || 'To do', b.priority || 'Medium', b.category || 'Design',
       b.startDate || localDate(), b.dueDate || b.startDate || localDate(), projectId, me, assigneeId]);
    res.status(201).json(await loadTask(r.insertId, me));
  } catch (e) { next(e); }
});

const FIELDS = { title: 'title', desc: 'description', status: 'status', priority: 'priority', category: 'category',
                 startDate: 'start_date', dueDate: 'due_date', projectId: 'project_id', assigneeId: 'assignee_id' };

// PUT replaces the task (full body required, missing optional fields reset). PATCH changes only the fields sent.
function updater(full) {
  return async (req, res, next) => {
    try {
      const me = req.userId;
      const id = parseId(req.params.id);
      const access = id && (await taskAccess(me, id));
      if (!access) return res.status(404).json({ error: 'Task not found' });
      const b = { ...(req.body || {}) };
      if (full) { b.desc = b.desc ?? ''; b.projectId = b.projectId ?? null; b.assigneeId = b.assigneeId ?? null; }
      const err = validateTask(b, { partial: !full, requireAll: full, current: access.task });
      if (err) return res.status(400).json({ error: err });

      const keys = Object.keys(FIELDS).filter((k) => b[k] !== undefined);
      if (!keys.length) return res.status(400).json({ error: 'nothing to update' });
      // Assignees (who are not creator/owner) may only change the status
      const allowed = access.manage ? keys : keys.filter((k) => k === 'status');
      if (!access.manage && (!access.contribute || allowed.length !== keys.length)) {
        return res.status(403).json({ error: access.contribute ? 'You can only change the status of this task' : 'You do not have permission to edit this task' });
      }

      const projectId = b.projectId !== undefined ? b.projectId : access.task.project_id;
      const assigneeId = b.assigneeId !== undefined ? b.assigneeId : access.task.assignee_id;
      if (b.projectId !== undefined || b.assigneeId !== undefined) {
        const bad = await checkPlacement(me, projectId, assigneeId);
        if (bad) return res.status(bad.status).json({ error: bad.error });
      }
      const sets = keys.map((k) => `${FIELDS[k]} = ?`);
      const params = keys.map((k) => (k === 'title' ? b[k].trim() : b[k]));
      await getPool().query(`UPDATE tasks SET ${sets.join(', ')} WHERE id = ?`, [...params, id]);
      res.json(await loadTask(id, me));
    } catch (e) { next(e); }
  };
}
router.put('/:id', updater(true));
router.patch('/:id', updater(false));

router.delete('/:id', async (req, res, next) => {
  try {
    const id = parseId(req.params.id);
    const access = id && (await taskAccess(req.userId, id));
    if (!access) return res.status(404).json({ error: 'Task not found' });
    if (!access.manage) return res.status(403).json({ error: 'Only the creator or the project owner can delete this task' });
    await getPool().query('DELETE FROM tasks WHERE id = ?', [id]);
    res.status(204).end();
  } catch (e) { next(e); }
});

// ---- checklist of a task ----
router.get('/:id/checklist', async (req, res, next) => {
  try {
    const id = parseId(req.params.id);
    if (!id || !(await taskAccess(req.userId, id))) return res.status(404).json({ error: 'Task not found' });
    const [items] = await getPool().query('SELECT * FROM checklist_items WHERE task_id = ? ORDER BY id', [id]);
    res.json(items.map(toItem));
  } catch (e) { next(e); }
});

router.post('/:id/checklist', async (req, res, next) => {
  try {
    const id = parseId(req.params.id);
    const access = id && (await taskAccess(req.userId, id));
    if (!access) return res.status(404).json({ error: 'Task not found' });
    if (!access.contribute) return res.status(403).json({ error: 'You do not have permission to change this checklist' });
    const text = typeof (req.body || {}).text === 'string' ? req.body.text.trim() : '';
    if (!text) return res.status(400).json({ error: 'text is required' });
    if (text.length > 255) return res.status(400).json({ error: 'text is too long (max 255)' });
    const [r] = await getPool().query('INSERT INTO checklist_items (task_id, label) VALUES (?, ?)', [id, text]);
    const [rows] = await getPool().query('SELECT * FROM checklist_items WHERE id = ?', [r.insertId]);
    res.status(201).json(toItem(rows[0]));
  } catch (e) { next(e); }
});

module.exports = router;
