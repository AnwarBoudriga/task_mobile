const express = require('express');
const { getPool } = require('../db');
const { requireAuth } = require('../auth');
const { taskAccess } = require('../access');
const { parseId } = require('../util');

const router = express.Router();
router.use(requireAuth);
const toItem = (r) => ({ id: r.id, taskId: r.task_id, text: r.label, done: !!r.done });

// Loads the item and checks that the user can contribute to its task (otherwise 404 / 403)
async function guard(req, res) {
  const id = parseId(req.params.id);
  if (!id) { res.status(404).json({ error: 'Item not found' }); return null; }
  const [rows] = await getPool().query('SELECT * FROM checklist_items WHERE id = ?', [id]);
  const access = rows[0] && (await taskAccess(req.userId, rows[0].task_id));
  if (!access) { res.status(404).json({ error: 'Item not found' }); return null; }
  if (!access.contribute) { res.status(403).json({ error: 'You do not have permission to change this checklist' }); return null; }
  return rows[0];
}

// PATCH /api/checklist/:id  {done?: bool, text?: string}
router.patch('/:id', async (req, res, next) => {
  try {
    const item = await guard(req, res);
    if (!item) return;
    const b = req.body || {};
    const sets = [];
    const params = [];
    if (b.done !== undefined) { sets.push('done = ?'); params.push(b.done ? 1 : 0); }
    if (b.text !== undefined) {
      if (typeof b.text !== 'string' || !b.text.trim()) return res.status(400).json({ error: 'text cannot be empty' });
      if (b.text.length > 255) return res.status(400).json({ error: 'text is too long (max 255)' });
      sets.push('label = ?'); params.push(b.text.trim());
    }
    if (!sets.length) return res.status(400).json({ error: 'nothing to update' });
    await getPool().query(`UPDATE checklist_items SET ${sets.join(', ')} WHERE id = ?`, [...params, item.id]);
    const [rows] = await getPool().query('SELECT * FROM checklist_items WHERE id = ?', [item.id]);
    res.json(toItem(rows[0]));
  } catch (e) { next(e); }
});

router.delete('/:id', async (req, res, next) => {
  try {
    const item = await guard(req, res);
    if (!item) return;
    await getPool().query('DELETE FROM checklist_items WHERE id = ?', [item.id]);
    res.status(204).end();
  } catch (e) { next(e); }
});

module.exports = router;
