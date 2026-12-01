const express = require('express');
const { getPool } = require('../db');
const { requireAuth } = require('../auth');
const { projectRole } = require('../access');
const { toIso, parseId } = require('../util');

const router = express.Router();
router.use(requireAuth);

const MSG_SELECT = `SELECT m.*, u.name AS sender_name, p.name AS project_name
  FROM messages m JOIN users u ON u.id = m.sender_id JOIN projects p ON p.id = m.project_id`;
const MEMBER_OF = '(SELECT project_id FROM project_members WHERE user_id = ?)';

const toMsg = (r, me) => ({
  id: r.id,
  projectId: r.project_id,
  projectName: r.project_name,
  senderId: r.sender_id,
  senderName: r.sender_name,
  text: r.body,
  createdAt: toIso(r.created_at),
  mine: r.sender_id === me,
});

// GET /api/messages?projectId=&limit=50&before=<id>&after=<id>     (oldest first)
//   no projectId -> messages of all your projects
//   before -> older page (scroll up)   after -> only newer messages (cheap polling)
router.get('/', async (req, res, next) => {
  try {
    const me = req.userId;
    const limit = Math.min(Math.max(parseInt(req.query.limit, 10) || 50, 1), 100);
    const where = [`m.project_id IN ${MEMBER_OF}`];
    const params = [me];
    if (req.query.projectId) {
      const pid = parseId(req.query.projectId);
      if (!pid) return res.status(400).json({ error: 'projectId must be a number' });
      if (!(await projectRole(me, pid))) return res.status(403).json({ error: 'You are not a member of this project' });
      where.push('m.project_id = ?'); params.push(pid);
    }
    const before = req.query.before !== undefined ? parseId(req.query.before) : null;
    const after = req.query.after !== undefined ? parseId(req.query.after) : null;
    if (req.query.before !== undefined && !before) return res.status(400).json({ error: 'before must be a number' });
    if (req.query.after !== undefined && !after) return res.status(400).json({ error: 'after must be a number' });
    if (before) { where.push('m.id < ?'); params.push(before); }
    if (after) { where.push('m.id > ?'); params.push(after); }
    const order = after ? 'ASC' : 'DESC';
    const [rows] = await getPool().query(`${MSG_SELECT} WHERE ${where.join(' AND ')} ORDER BY m.id ${order} LIMIT ?`, [...params, limit]);
    if (!after) rows.reverse();
    res.json(rows.map((r) => toMsg(r, me)));
  } catch (e) { next(e); }
});

// POST /api/messages {projectId, text}   members only
router.post('/', async (req, res, next) => {
  try {
    const me = req.userId;
    const b = req.body || {};
    const text = typeof b.text === 'string' ? b.text.trim() : '';
    if (!text) return res.status(400).json({ error: 'text is required' });
    if (text.length > 2000) return res.status(400).json({ error: 'message too long (max 2000)' });
    if (!Number.isInteger(b.projectId) || b.projectId < 1) return res.status(400).json({ error: 'projectId is required' });
    if (!(await projectRole(me, b.projectId))) return res.status(403).json({ error: 'You are not a member of this project' });
    const [r] = await getPool().query('INSERT INTO messages (project_id, sender_id, body) VALUES (?, ?, ?)', [b.projectId, me, text]);
    // your own message counts as read
    await getPool().query('UPDATE project_members SET last_read_message_id = GREATEST(last_read_message_id, ?) WHERE project_id = ? AND user_id = ?', [r.insertId, b.projectId, me]);
    const [rows] = await getPool().query(`${MSG_SELECT} WHERE m.id = ?`, [r.insertId]);
    res.status(201).json(toMsg(rows[0], me));
  } catch (e) { next(e); }
});

// GET /api/messages/unread -> [{projectId, projectName, unread}] for projects with unread messages from others
router.get('/unread', async (req, res, next) => {
  try {
    const [rows] = await getPool().query(
      `SELECT p.id AS project_id, p.name AS project_name, COUNT(m.id) AS unread
       FROM project_members pm
       JOIN projects p ON p.id = pm.project_id
       JOIN messages m ON m.project_id = pm.project_id AND m.id > pm.last_read_message_id AND m.sender_id <> pm.user_id
       WHERE pm.user_id = ? GROUP BY p.id, p.name HAVING unread > 0 ORDER BY MAX(m.id) DESC`, [req.userId]);
    res.json(rows.map((r) => ({ projectId: r.project_id, projectName: r.project_name, unread: Number(r.unread) })));
  } catch (e) { next(e); }
});

// POST /api/messages/read {projectId} -> marks everything in that project as read
router.post('/read', async (req, res, next) => {
  try {
    const pid = Number((req.body || {}).projectId);
    if (!Number.isInteger(pid) || pid < 1) return res.status(400).json({ error: 'projectId is required' });
    if (!(await projectRole(req.userId, pid))) return res.status(403).json({ error: 'You are not a member of this project' });
    await getPool().query(
      `UPDATE project_members SET last_read_message_id = COALESCE((SELECT MAX(id) FROM messages WHERE project_id = ?), 0)
       WHERE project_id = ? AND user_id = ?`, [pid, pid, req.userId]);
    res.status(204).end();
  } catch (e) { next(e); }
});

module.exports = router;
