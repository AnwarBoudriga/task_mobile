const mysql = require('mysql2/promise');
const config = require('./config');
const { runMigrations } = require('./migrations');

const { name: DB_NAME, ...server } = config.db;

let pool;
function getPool() {
  if (!pool) {
    pool = mysql.createPool({
      host: server.host,
      port: server.port,
      user: server.user,
      password: server.password,
      database: DB_NAME,
      waitForConnections: true,
      connectionLimit: 10,
      dateStrings: true, // DATE -> 'YYYY-MM-DD', TIMESTAMP -> 'YYYY-MM-DD HH:MM:SS'
      charset: 'utf8mb4',
    });
    // Every connection speaks UTC, so TIMESTAMP values are the same wherever the server runs (see util.toIso)
    pool.pool.on('connection', (conn) => conn.query("SET time_zone = '+00:00'"));
  }
  return pool;
}

// Creates the database if needed and applies pending migrations
async function initDb() {
  const conn = await mysql.createConnection({ ...server, multipleStatements: true });
  try {
    await conn.query(`CREATE DATABASE IF NOT EXISTS \`${DB_NAME}\` CHARACTER SET utf8mb4 COLLATE utf8mb4_unicode_ci`);
    await conn.query(`USE \`${DB_NAME}\``);
    await runMigrations(conn, DB_NAME);
  } finally {
    await conn.end();
  }
}

module.exports = { getPool, initDb };
