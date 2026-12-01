const test = require('node:test');
const assert = require('node:assert/strict');
const { hashPassword, verifyPassword, signToken, verifyToken } = require('../src/crypto');
const { rateLimit } = require('../src/security');
const { isValidDate, toIso, parseId } = require('../src/util');
const { validateTask, validateProject, validateRegister } = require('../src/validators');

const SECRET = 'test-secret';

test('password: correct one verifies, wrong one and garbage do not', async () => {
  const h = await hashPassword('Sup3r-secret');
  assert.ok(h.startsWith('scrypt$'));
  assert.equal(await verifyPassword('Sup3r-secret', h), true);
  assert.equal(await verifyPassword('wrong', h), false);
  assert.equal(await verifyPassword('x', null), false);
  assert.equal(await verifyPassword('x', 'plaintext'), false);
});

test('password: same password gives different hashes (random salt)', async () => {
  assert.notEqual(await hashPassword('abcdefgh'), await hashPassword('abcdefgh'));
});

test('jwt: round trip', () => {
  const t = signToken({ sub: 7 }, SECRET, 60);
  assert.equal(verifyToken(t, SECRET).sub, 7);
});

test('jwt: wrong secret, tampered payload, expired and alg=none are rejected', () => {
  const now = Date.now();
  const t = signToken({ sub: 7 }, SECRET, 60, now);
  assert.equal(verifyToken(t, 'other', now), null);
  const [h, , s] = t.split('.');
  const forged = Buffer.from(JSON.stringify({ sub: 1, exp: 9999999999 })).toString('base64url');
  assert.equal(verifyToken(`${h}.${forged}.${s}`, SECRET, now), null);
  assert.equal(verifyToken(t, SECRET, now + 61_000), null);
  const none = Buffer.from(JSON.stringify({ alg: 'none', typ: 'JWT' })).toString('base64url');
  assert.equal(verifyToken(`${none}.${forged}.`, SECRET, now), null);
  assert.equal(verifyToken('garbage', SECRET), null);
  assert.equal(verifyToken(undefined, SECRET), null);
});

test('rateLimit: blocks after max, resets after the window', () => {
  let t = 1000;
  const rl = rateLimit({ windowMs: 1000, max: 2, now: () => t });
  const run = () => {
    let out = { status: 200 };
    const res = { setHeader() {}, status(c) { out.status = c; return this; }, json() {} };
    rl({ ip: '1.1.1.1' }, res, () => {});
    return out.status;
  };
  assert.deepEqual([run(), run(), run()], [200, 200, 429]);
  t += 1500;
  assert.equal(run(), 200);
});

test('dates: only real calendar dates are valid', () => {
  assert.equal(isValidDate('2026-02-28'), true);
  assert.equal(isValidDate('2026-02-31'), false);
  assert.equal(isValidDate('2026-2-3'), false);
  assert.equal(isValidDate(null), false);
});

test('toIso marks MySQL timestamps as UTC; parseId is strict', () => {
  assert.equal(toIso('2026-11-30 20:28:05'), '2026-11-30T20:28:05Z');
  assert.equal(toIso(null), null);
  assert.equal(parseId('12'), 12);
  assert.equal(parseId('1.5'), null);
  assert.equal(parseId('abc'), null);
  assert.equal(parseId('0'), null);
});

test('task validation: dueDate must not be before startDate', () => {
  const ok = { title: 'A', startDate: '2026-01-01', dueDate: '2026-01-02' };
  assert.equal(validateTask(ok), null);
  assert.match(validateTask({ ...ok, dueDate: '2025-12-31' }), /dueDate cannot be before startDate/);
});

test('task validation: PATCH compares with the stored dates', () => {
  const current = { start_date: '2026-03-10', due_date: '2026-03-20' };
  assert.match(validateTask({ dueDate: '2026-03-01' }, { partial: true, current }), /before startDate/);
  assert.match(validateTask({ startDate: '2026-04-01' }, { partial: true, current }), /before startDate/);
  assert.equal(validateTask({ status: 'Completed' }, { partial: true, current }), null);
});

test('task validation: PUT needs the full body, category is a closed list', () => {
  assert.match(validateTask({ title: 'A' }, { requireAll: true }), /status is required/);
  assert.match(validateTask({ title: 'A', category: 'Cooking' }), /category must be one of/);
  assert.match(validateTask({ title: 'A', status: 'Done' }), /status must be one of/);
  assert.match(validateTask({ title: 'A', assigneeId: 'x' }), /assigneeId/);
  assert.equal(validateTask({ title: 'A', assigneeId: null, projectId: null }), null);
});

test('project + register validation', () => {
  assert.match(validateProject({ name: '' }), /name is required/);
  assert.match(validateProject({ name: 'P', dueDate: '2026-13-01' }), /dueDate/);
  assert.equal(validateProject({ name: 'P', dueDate: null }), null);
  assert.match(validateProject({ name: 'P' }, { requireAll: true }), /dueDate is required/);
  assert.match(validateRegister({ name: 'Al', email: 'nope', password: '12345678' }), /email/);
  assert.match(validateRegister({ name: 'Al', email: 'a@b.co', password: 'short' }), /password/);
  assert.equal(validateRegister({ name: 'Al', email: 'a@b.co', password: '12345678' }), null);
});
