require('dotenv').config();

const e = process.env;
const env = e.NODE_ENV || 'development';
const isProd = env === 'production';

if (isProd) {
  if (!e.JWT_SECRET || e.JWT_SECRET.length < 32) throw new Error('JWT_SECRET (at least 32 characters) is required in production');
  if (!e.DB_PASSWORD) throw new Error('DB_PASSWORD must not be empty in production');
}

module.exports = {
  env,
  isProd,
  port: Number(e.PORT) || 3000,
  db: {
    host: e.DB_HOST || 'localhost',
    port: Number(e.DB_PORT) || 3306,
    user: e.DB_USER || 'root',
    password: e.DB_PASSWORD || '',
    name: e.DB_NAME || 'task_app',
  },
  // Development fallback only. Production refuses to start without a real secret (see above).
  jwtSecret: e.JWT_SECRET || 'dev-only-insecure-secret-change-me',
  jwtExpiresInSec: Number(e.JWT_EXPIRES_IN_SEC) || 7 * 24 * 3600,
  // Comma separated list of allowed browser origins. Mobile apps do not need CORS.
  corsOrigins: (e.CORS_ORIGINS || '').split(',').map((s) => s.trim()).filter(Boolean),
  trustProxy: e.TRUST_PROXY === 'true',
  // Demo users/projects are created only outside production unless SEED_DEMO=true
  seedDemo: e.SEED_DEMO ? e.SEED_DEMO === 'true' : !isProd,
  demoPassword: e.DEMO_PASSWORD || 'Demo1234!',
};
