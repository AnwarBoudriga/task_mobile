const pad = (n) => String(n).padStart(2, '0');

// 'YYYY-MM-DD' in the server's LOCAL time (not UTC), optionally shifted by N days
function localDate(offsetDays = 0) {
  const d = new Date();
  d.setDate(d.getDate() + offsetDays);
  return `${d.getFullYear()}-${pad(d.getMonth() + 1)}-${pad(d.getDate())}`;
}

const DATE_RE = /^\d{4}-\d{2}-\d{2}$/;

// true only for real calendar dates ('2026-02-31' is rejected)
function isValidDate(s) {
  if (typeof s !== 'string' || !DATE_RE.test(s)) return false;
  const [y, m, d] = s.split('-').map(Number);
  const dt = new Date(Date.UTC(y, m - 1, d));
  return dt.getUTCFullYear() === y && dt.getUTCMonth() === m - 1 && dt.getUTCDate() === d;
}

// MySQL TIMESTAMP ('YYYY-MM-DD HH:MM:SS', session time zone = UTC, see db.js) -> ISO 8601 with 'Z'
function toIso(ts) {
  if (!ts) return null;
  const s = String(ts);
  return /^\d{4}-\d{2}-\d{2} \d{2}:\d{2}:\d{2}/.test(s) ? `${s.slice(0, 10)}T${s.slice(11, 19)}Z` : s;
}

// Route parameter -> positive integer, or null
function parseId(v) {
  const n = Number(v);
  return Number.isInteger(n) && n > 0 ? n : null;
}

const EMAIL_RE = /^[^\s@]+@[^\s@]+\.[^\s@]{2,}$/;

module.exports = { localDate, DATE_RE, isValidDate, toIso, parseId, EMAIL_RE };
