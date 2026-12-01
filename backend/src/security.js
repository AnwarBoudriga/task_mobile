// Small security middleware with no external dependencies.

// Subset of the helmet defaults that matter for a JSON API.
function securityHeaders(_req, res, next) {
  res.setHeader('X-Content-Type-Options', 'nosniff');
  res.setHeader('X-Frame-Options', 'DENY');
  res.setHeader('Referrer-Policy', 'no-referrer');
  res.setHeader('Cross-Origin-Resource-Policy', 'same-site');
  res.setHeader('Content-Security-Policy', "default-src 'none'; frame-ancestors 'none'");
  res.setHeader('Strict-Transport-Security', 'max-age=15552000; includeSubDomains');
  res.removeHeader('X-Powered-By');
  next();
}

// Fixed-window in-memory rate limiter, per client IP. For several server instances use a shared store (Redis).
function rateLimit({ windowMs, max, message = 'Too many requests, please try again later', now = () => Date.now() }) {
  const hits = new Map();
  const timer = setInterval(() => {
    const t = now();
    for (const [k, v] of hits) if (v.reset <= t) hits.delete(k);
  }, windowMs);
  timer.unref();
  const mw = (req, res, next) => {
    const t = now();
    const key = req.ip || 'unknown';
    let e = hits.get(key);
    if (!e || e.reset <= t) { e = { count: 0, reset: t + windowMs }; hits.set(key, e); }
    e.count += 1;
    res.setHeader('RateLimit-Limit', String(max));
    res.setHeader('RateLimit-Remaining', String(Math.max(0, max - e.count)));
    if (e.count > max) {
      res.setHeader('Retry-After', String(Math.ceil((e.reset - t) / 1000)));
      return res.status(429).json({ error: message });
    }
    next();
  };
  mw.reset = () => hits.clear();
  return mw;
}

module.exports = { securityHeaders, rateLimit };
