const express = require('express');
const config = require('../config');
const { getPool } = require('../db');
const { hashPassword, verifyPassword, signToken } = require('../crypto');
const { validateRegister } = require('../validators');
const { requireAuth } = require('../auth');

const router = express.Router();
const toUser = (r) => ({ id: r.id, name: r.name, email: r.email });
const issue = (u) => ({ token: signToken({ sub: u.id }, config.jwtSecret, config.jwtExpiresInSec), user: toUser(u) });

// Hash compared when the email is unknown, so response time does not reveal which emails exist
let dummyHash;

router.post('/register', async (req, res, next) => {
  try {
    const b = req.body || {};
    const err = validateRegister(b);
    if (err) return res.status(400).json({ error: err });
    const email = b.email.trim().toLowerCase();
    const [exists] = await getPool().query('SELECT id FROM users WHERE email = ?', [email]);
    if (exists.length) return res.status(409).json({ error: 'This email is already registered' });
    const hash = await hashPassword(b.password);
    const [r] = await getPool().query('INSERT INTO users (name, email, password_hash) VALUES (?, ?, ?)', [b.name.trim(), email, hash]);
    res.status(201).json(issue({ id: r.insertId, name: b.name.trim(), email }));
  } catch (e) {
    if (e.code === 'ER_DUP_ENTRY') return res.status(409).json({ error: 'This email is already registered' });
    next(e);
  }
});

router.post('/login', async (req, res, next) => {
  try {
    const b = req.body || {};
    if (typeof b.email !== 'string' || typeof b.password !== 'string') return res.status(400).json({ error: 'email and password are required' });
    const [rows] = await getPool().query('SELECT id, name, email, password_hash FROM users WHERE email = ?', [b.email.trim().toLowerCase()]);
    const user = rows[0];
    dummyHash = dummyHash || (await hashPassword('dummy-password'));
    const ok = await verifyPassword(b.password, user ? user.password_hash : dummyHash);
    if (!user || !ok) return res.status(401).json({ error: 'Incorrect email or password' });
    res.json(issue(user));
  } catch (e) { next(e); }
});

router.get('/me', requireAuth, async (req, res, next) => {
  try {
    const [rows] = await getPool().query('SELECT id, name, email FROM users WHERE id = ?', [req.userId]);
    res.json(toUser(rows[0]));
  } catch (e) { next(e); }
});

module.exports = router;
