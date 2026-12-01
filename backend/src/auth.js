const config = require('./config');
const { verifyToken } = require('./crypto');
const { getPool } = require('./db');

// Requires "Authorization: Bearer <jwt>". Sets req.userId. The user must still exist.
async function requireAuth(req, res, next) {
  try {
    const [scheme, token] = (req.headers.authorization || '').split(' ');
    if (scheme !== 'Bearer' || !token) return res.status(401).json({ error: 'Authentication required' });
    const payload = verifyToken(token, config.jwtSecret);
    const id = payload && Number(payload.sub);
    if (!id) return res.status(401).json({ error: 'Invalid or expired token' });
    const [rows] = await getPool().query('SELECT id FROM users WHERE id = ?', [id]);
    if (!rows.length) return res.status(401).json({ error: 'Invalid or expired token' });
    req.userId = id;
    next();
  } catch (e) { next(e); }
}

module.exports = { requireAuth };
