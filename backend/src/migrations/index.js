// Ordered, run-once migrations. Applied names are stored in `schema_migrations`.
const fs = require('fs');
const path = require('path');

async function addColumnIfMissing(conn, db, table, column, ddl) {
  const [r] = await conn.query(
    'SELECT 1 FROM information_schema.COLUMNS WHERE TABLE_SCHEMA = ? AND TABLE_NAME = ? AND COLUMN_NAME = ?', [db, table, column]);
  if (!r.length) await conn.query(`ALTER TABLE \`${table}\` ADD COLUMN ${ddl}`);
}

const migrations = [
  {
    name: '001_init',
    async up(conn) {
      await conn.query(fs.readFileSync(path.join(__dirname, '001_init.sql'), 'utf8'));
    },
  },
  {
    // v2 databases created before project_id / created_by existed
    name: '002_legacy_task_columns',
    async up(conn, db) {
      await addColumnIfMissing(conn, db, 'tasks', 'project_id', 'project_id INT UNSIGNED NULL');
      await addColumnIfMissing(conn, db, 'tasks', 'created_by', 'created_by INT UNSIGNED NULL');
      const [fks] = await conn.query(
        "SELECT CONSTRAINT_NAME FROM information_schema.TABLE_CONSTRAINTS WHERE TABLE_SCHEMA = ? AND TABLE_NAME = 'tasks' AND CONSTRAINT_TYPE = 'FOREIGN KEY'", [db]);
      const names = fks.map((f) => f.CONSTRAINT_NAME);
      if (!names.includes('fk_tasks_project')) await conn.query('ALTER TABLE tasks ADD CONSTRAINT fk_tasks_project FOREIGN KEY (project_id) REFERENCES projects(id) ON DELETE SET NULL');
      if (!names.includes('fk_tasks_creator')) await conn.query('ALTER TABLE tasks ADD CONSTRAINT fk_tasks_creator FOREIGN KEY (created_by) REFERENCES users(id) ON DELETE SET NULL');
    },
  },
  {
    // authentication, project membership, task assignee, per-member read marker for chat
    name: '003_auth_members_assignee',
    async up(conn, db) {
      await addColumnIfMissing(conn, db, 'users', 'password_hash', 'password_hash VARCHAR(255) NULL');
      await addColumnIfMissing(conn, db, 'tasks', 'assignee_id', 'assignee_id INT UNSIGNED NULL');
      await conn.query('ALTER TABLE tasks ADD INDEX idx_tasks_assignee (assignee_id)');
      await conn.query('ALTER TABLE tasks ADD CONSTRAINT fk_tasks_assignee FOREIGN KEY (assignee_id) REFERENCES users(id) ON DELETE SET NULL');
      await conn.query(`CREATE TABLE IF NOT EXISTS project_members (
        project_id           INT UNSIGNED NOT NULL,
        user_id              INT UNSIGNED NOT NULL,
        role                 ENUM('owner','member') NOT NULL DEFAULT 'member',
        last_read_message_id INT UNSIGNED NOT NULL DEFAULT 0,
        joined_at            TIMESTAMP NOT NULL DEFAULT CURRENT_TIMESTAMP,
        PRIMARY KEY (project_id, user_id),
        INDEX idx_members_user (user_id),
        CONSTRAINT fk_members_project FOREIGN KEY (project_id) REFERENCES projects(id) ON DELETE CASCADE,
        CONSTRAINT fk_members_user FOREIGN KEY (user_id) REFERENCES users(id) ON DELETE CASCADE
      ) ENGINE=InnoDB`);
      await conn.query("INSERT IGNORE INTO project_members (project_id, user_id, role) SELECT id, owner_id, 'owner' FROM projects");
      await conn.query('UPDATE tasks SET assignee_id = created_by WHERE assignee_id IS NULL AND created_by IS NOT NULL');
    },
  },
];

async function runMigrations(conn, db) {
  await conn.query('CREATE TABLE IF NOT EXISTS schema_migrations (name VARCHAR(100) NOT NULL PRIMARY KEY, applied_at TIMESTAMP NOT NULL DEFAULT CURRENT_TIMESTAMP)');
  const [done] = await conn.query('SELECT name FROM schema_migrations');
  const applied = new Set(done.map((r) => r.name));
  for (const m of migrations) {
    if (applied.has(m.name)) continue;
    await m.up(conn, db);
    await conn.query('INSERT INTO schema_migrations (name) VALUES (?)', [m.name]);
    console.log(`Migration applied: ${m.name}`);
  }
}

module.exports = { runMigrations, migrations };
