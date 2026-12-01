// Demo data (development only by default). Runs on startup when SEED_DEMO is on; only fills EMPTY tables. Also: npm run seed
const config = require('./config');
const { getPool, initDb } = require('./db');
const { hashPassword } = require('./crypto');
const { localDate } = require('./util');

async function seedDemo() {
  const pool = getPool();
  const hash = await hashPassword(config.demoPassword);

  const [[{ nu }]] = await pool.query('SELECT COUNT(*) AS nu FROM users');
  if (nu === 0) {
    await pool.query('INSERT INTO users (name, email, password_hash) VALUES ?', [[
      ['Emma Wilson', 'emma@example.com', hash],
      ['Olivia Martin', 'olivia@example.com', hash],
      ['Lucas Bernard', 'lucas@example.com', hash],
    ]]);
    const [u] = await pool.query("SELECT id, email FROM users WHERE email IN ('emma@example.com','olivia@example.com','lucas@example.com')");
    const id = Object.fromEntries(u.map((r) => [r.email.split('@')[0], r.id]));
    await pool.query('INSERT INTO projects (name, description, owner_id, due_date) VALUES ?', [[
      ['Website redesign', 'New marketing website: homepage, design system and handoff.', id.emma, localDate(6)],
      ['Mobile app', 'Mobile checkout experience and wireframes.', id.emma, localDate(20)],
      ['Brand guidelines', 'Logo usage, colors and typography rules.', id.olivia, localDate(12)],
      ['Marketing campaign', 'Q1 launch campaign planning.', id.lucas, localDate(14)],
    ]]);
    const [p] = await pool.query('SELECT id, name FROM projects ORDER BY id');
    const pid = Object.fromEntries(p.map((r) => [r.name, r.id]));
    // project, user, role
    await pool.query('INSERT INTO project_members (project_id, user_id, role) VALUES ?', [[
      [pid['Website redesign'], id.emma, 'owner'], [pid['Website redesign'], id.olivia, 'member'],
      [pid['Mobile app'], id.emma, 'owner'], [pid['Mobile app'], id.lucas, 'member'],
      [pid['Brand guidelines'], id.olivia, 'owner'], [pid['Brand guidelines'], id.emma, 'member'],
      [pid['Marketing campaign'], id.lucas, 'owner'], [pid['Marketing campaign'], id.emma, 'member'],
    ]]);
    await pool.query('INSERT INTO messages (project_id, sender_id, body) VALUES ?', [[
      [pid['Website redesign'], id.olivia, 'The homepage brief is ready for review.'],
      [pid['Mobile app'], id.lucas, "Wireframes look great. Let's sync at 11:30."],
    ]]);

    // title, desc, status, priority, category, start, due, project, created_by, assignee
    const W = pid['Website redesign'], M = pid['Mobile app'], B = pid['Brand guidelines'], C = pid['Marketing campaign'];
    await pool.query(
      `INSERT INTO tasks (title, description, status, priority, category, start_date, due_date, project_id, created_by, assignee_id) VALUES ?`, [[
        ['Design homepage', 'Create a clear, welcoming homepage for the new website. Explore layouts, then prepare the final design for handoff.', 'In progress', 'High', 'Design', localDate(-3), localDate(0), W, id.emma, id.emma],
        ['Review wireframes', 'Review the mobile checkout experience. Share feedback and sign off.', 'To do', 'Medium', 'Design', localDate(0), localDate(3), M, id.emma, id.lucas],
        ['Team check-in', "Go over this week's priorities and next steps with the project team.", 'Completed', 'Low', 'Marketing', localDate(-2), localDate(-2), W, id.emma, id.olivia],
        ['Update design system', 'Refine buttons, inputs and cards. Document the updated components.', 'To do', 'Medium', 'Design', localDate(0), localDate(6), W, id.emma, id.emma],
        ['Draft brand guidelines', 'Write the first version of the brand guidelines.', 'To do', 'Medium', 'Design', localDate(0), localDate(9), B, id.olivia, id.emma],
        ['Plan launch campaign', 'Outline channels, budget and timeline.', 'In progress', 'High', 'Marketing', localDate(-1), localDate(12), C, id.lucas, id.lucas],
      ]]);
    const [[first]] = await pool.query("SELECT id FROM tasks WHERE title = 'Design homepage' LIMIT 1");
    await pool.query('INSERT INTO checklist_items (task_id, label, done) VALUES ?', [[
      [first.id, 'Explore visual directions', 1],
      [first.id, 'Prepare final design', 0],
    ]]);
  }
  // Databases upgraded from the no-login version: give the existing demo users a password
  await pool.query('UPDATE users SET password_hash = ? WHERE password_hash IS NULL', [hash]);
}

module.exports = { seedDemo };

if (require.main === module) {
  initDb().then(seedDemo).then(() => { console.log('Seed done.'); return getPool().end(); })
    .catch((e) => { console.error(e.message); process.exit(1); });
}
