// Authorization rules in one place.
//
// Project roles:   owner  -> everything on the project (edit, delete, invite/remove members, manage all its tasks)
//                  member -> sees the project, its tasks and chat; can create tasks and chat
// Task permissions:
//   view        creator, assignee, or any member of the task's project
//   contribute  (status, checklist) creator, assignee, project owner
//   manage      (edit all fields, delete) creator, project owner
const { getPool } = require('./db');

async function projectRole(userId, projectId) {
  const [rows] = await getPool().query('SELECT role FROM project_members WHERE project_id = ? AND user_id = ?', [projectId, userId]);
  return rows.length ? rows[0].role : null;
}

async function rolesOf(userId) {
  const [rows] = await getPool().query('SELECT project_id, role FROM project_members WHERE user_id = ?', [userId]);
  return new Map(rows.map((r) => [r.project_id, r.role]));
}

function permsFor(task, userId, role) {
  const creator = task.created_by === userId;
  const assignee = task.assignee_id === userId;
  const view = creator || assignee || role != null;
  const manage = creator || role === 'owner';
  const contribute = manage || assignee;
  return { view, manage, contribute, role };
}

// Returns { task, ...perms } or null when the task does not exist or the user cannot see it (404 either way).
async function taskAccess(userId, taskId) {
  const [rows] = await getPool().query('SELECT * FROM tasks WHERE id = ?', [taskId]);
  if (!rows.length) return null;
  const task = rows[0];
  const role = task.project_id ? await projectRole(userId, task.project_id) : null;
  const perms = permsFor(task, userId, role);
  return perms.view ? { task, ...perms } : null;
}

module.exports = { projectRole, rolesOf, permsFor, taskAccess };
