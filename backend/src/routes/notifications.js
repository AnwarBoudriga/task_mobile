const express = require('express');
const { getPool } = require('../db');
const { requireAuth } = require('../auth');
const { localDate } = require('../util');

const router = express.Router();
router.use(requireAuth);

// GET /api/notifications
// Structured on purpose: the app builds the (localized) text itself.
//   {type: 'overdue'|'today'|'soon', taskId, taskTitle, dueDate, projectName}   your unfinished tasks due within 3 days
//   {type: 'message', projectId, projectName, count}                            unread chat messages from others
router.get('/', async (req, res, next) => {
  try {
    const me = req.userId;
    const today = localDate();
    const [tasks] = await getPool().query(
      `SELECT t.id, t.title, t.due_date, p.name AS project_name FROM tasks t LEFT JOIN projects p ON p.id = t.project_id
       WHERE t.status <> 'Completed' AND t.due_date <= ? AND (t.assignee_id = ? OR (t.assignee_id IS NULL AND t.created_by = ?))
       ORDER BY t.due_date, t.id LIMIT 20`, [localDate(3), me, me]);
    const out = tasks.map((t) => ({
      type: t.due_date < today ? 'overdue' : t.due_date === today ? 'today' : 'soon',
      taskId: t.id,
      taskTitle: t.title,
      dueDate: t.due_date,
      projectName: t.project_name,
    }));
    const [msgs] = await getPool().query(
      `SELECT p.id AS project_id, p.name AS project_name, COUNT(m.id) AS cnt
       FROM project_members pm JOIN projects p ON p.id = pm.project_id
       JOIN messages m ON m.project_id = pm.project_id AND m.id > pm.last_read_message_id AND m.sender_id <> pm.user_id
       WHERE pm.user_id = ? GROUP BY p.id, p.name ORDER BY MAX(m.id) DESC LIMIT 10`, [me]);
    for (const m of msgs) out.push({ type: 'message', projectId: m.project_id, projectName: m.project_name, count: Number(m.cnt) });
    res.json(out);
  } catch (e) { next(e); }
});

module.exports = router;
