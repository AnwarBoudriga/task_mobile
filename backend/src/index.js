const config = require('./config');
const { initDb, getPool } = require('./db');
const { seedDemo } = require('./seed');
const { createApp } = require('./app');

initDb()
  .then(() => (config.seedDemo ? seedDemo() : null))
  .then(() => {
    const server = createApp().listen(config.port, '0.0.0.0', () => console.log(`API ready on http://localhost:${config.port}/api (${config.env})`));
    const stop = () => server.close(() => getPool().end().finally(() => process.exit(0)));
    process.on('SIGTERM', stop);
    process.on('SIGINT', stop);
  })
  .catch((e) => { console.error('Startup failed:', e.message); process.exit(1); });
