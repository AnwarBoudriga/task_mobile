const { isValidDate, EMAIL_RE } = require('./util');

const STATUSES = ['To do', 'In progress', 'Completed'];
const PRIORITIES = ['Low', 'Medium', 'High'];
const CATEGORIES = ['Design', 'Development', 'Marketing'];

const isId = (v) => Number.isInteger(v) && v > 0;

/**
 * Validates a task body. Returns an error message or null.
 *  - POST / PUT (partial = false): title, status, priority, category, startDate, dueDate are required for PUT; POST allows defaults.
 *  - PATCH (partial = true): only the fields that are present are checked.
 * `current` (DB row) is used by PATCH to check dueDate >= startDate against the stored values.
 */
function validateTask(b, { partial = false, requireAll = false, current = null } = {}) {
  if (!partial || b.title !== undefined) {
    if (typeof b.title !== 'string' || !b.title.trim()) return 'title is required';
    if (b.title.length > 255) return 'title is too long (max 255)';
  }
  if (requireAll) {
    for (const k of ['status', 'priority', 'category', 'startDate', 'dueDate']) {
      if (b[k] === undefined) return `${k} is required`;
    }
  }
  if (b.desc !== undefined && (typeof b.desc !== 'string' || b.desc.length > 10000)) return 'desc must be a string (max 10000)';
  if (b.status !== undefined && !STATUSES.includes(b.status)) return `status must be one of: ${STATUSES.join(', ')}`;
  if (b.priority !== undefined && !PRIORITIES.includes(b.priority)) return `priority must be one of: ${PRIORITIES.join(', ')}`;
  if (b.category !== undefined && !CATEGORIES.includes(b.category)) return `category must be one of: ${CATEGORIES.join(', ')}`;
  for (const k of ['startDate', 'dueDate']) {
    if (b[k] !== undefined && !isValidDate(b[k])) return `${k} must be a valid date (YYYY-MM-DD)`;
  }
  for (const k of ['projectId', 'assigneeId']) {
    if (b[k] !== undefined && b[k] !== null && !isId(b[k])) return `${k} must be a positive number or null`;
  }
  const start = b.startDate ?? current?.start_date;
  const due = b.dueDate ?? current?.due_date;
  if (start && due && due < start) return 'dueDate cannot be before startDate';
  return null;
}

function validateProject(b, { partial = false, requireAll = false } = {}) {
  if (!partial || b.name !== undefined) {
    if (typeof b.name !== 'string' || !b.name.trim()) return 'name is required';
    if (b.name.length > 190) return 'name is too long (max 190)';
  }
  if (requireAll && b.dueDate === undefined) return 'dueDate is required (use null for none)';
  if (b.description !== undefined && b.description !== null && (typeof b.description !== 'string' || b.description.length > 10000)) {
    return 'description must be a string (max 10000)';
  }
  if (b.dueDate !== undefined && b.dueDate !== null && !isValidDate(b.dueDate)) return 'dueDate must be a valid date (YYYY-MM-DD) or null';
  return null;
}

function validateRegister(b) {
  if (typeof b.name !== 'string' || b.name.trim().length < 2) return 'name must be at least 2 characters';
  if (b.name.trim().length > 120) return 'name is too long (max 120)';
  if (typeof b.email !== 'string' || !EMAIL_RE.test(b.email.trim()) || b.email.length > 190) return 'a valid email is required';
  if (typeof b.password !== 'string' || b.password.length < 8) return 'password must be at least 8 characters';
  if (b.password.length > 128) return 'password is too long (max 128)';
  return null;
}

module.exports = { STATUSES, PRIORITIES, CATEGORIES, validateTask, validateProject, validateRegister };
