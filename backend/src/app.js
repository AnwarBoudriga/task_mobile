const express = require('express');
const cors = require('cors');
const config = require('./config');
const { getPool } = require('./db');
const { securityHeaders, rateLimit } = require('./security');
const { STATUSES, PRIORITIES, CATEGORIES } = require('./validators');

function createApp({ authMax = 20, globalMax = 600 } = {}) {
  const app = express();
  app.disable('x-powered-by');
  if (config.trustProxy) app.set('trust proxy', 1); // behind nginx / a load balancer: real client IP for rate limiting

  app.use(securityHeaders);
  // Browsers (Flutter web) only get CORS headers for the origins you list in CORS_ORIGINS.
  // In development with no list, every origin is allowed; in production with no list, none is.
  app.use(cors({ origin: config.corsOrigins.length ? config.corsOrigins : !config.isProd }));
  app.use(express.json({ limit: '100kb' }));
  app.use(rateLimit({ windowMs: 15 * 60 * 1000, max: globalMax }));

  app.get('/api/health', async (_req, res) => {
    try { await getPool().query('SELECT 1'); res.json({ ok: true }); }
    catch { res.status(500).json({ ok: false }); }
  });
  // Allowed values for the closed lists (the app translates them for display)
  app.get('/api/meta', (_req, res) => res.json({ statuses: STATUSES, priorities: PRIORITIES, categories: CATEGORIES }));

  const authLimiter = rateLimit({ windowMs: 15 * 60 * 1000, max: authMax, message: 'Too many attempts, please try again in a few minutes' });
  app.use('/api/auth/login', authLimiter);
  app.use('/api/auth/register', authLimiter);
  app.use('/api/auth', require('./routes/auth'));
  app.use('/api/tasks', require('./routes/tasks'));
  app.use('/api/checklist', require('./routes/checklist'));
  app.use('/api/projects', require('./routes/projects'));
  app.use('/api/messages', require('./routes/messages'));
  app.use('/api/notifications', require('./routes/notifications'));

  app.use((_req, res) => res.status(404).json({ error: 'Not found' }));
  // eslint-disable-next-line no-unused-vars
  app.use((err, _req, res, _next) => {
    if (err.type === 'entity.parse.failed') return res.status(400).json({ error: 'Invalid JSON' });
    if (err.type === 'entity.too.large') return res.status(413).json({ error: 'Request body too large' });
    if (err.code === 'ER_NO_REFERENCED_ROW_2') return res.status(400).json({ error: 'Invalid reference (project or user does not exist)' });
    console.error(err);
    res.status(500).json({ error: 'Internal server error' });
  });
  return app;
}

module.exports = { createApp };
