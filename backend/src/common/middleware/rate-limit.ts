/**
 * In-memory per-IP, per-endpoint limiter (single process, no extra dependency).
 * Stricter limits where abuse is costly: auth, AI, and the image cutout
 * (CPU-heavy and public).
 */
export const RATE_LIMIT_WINDOW_MS = 60 * 1000;
export const RATE_LIMIT_RULES: Record<string, number> = {
  '/auth/login': 5,
  '/auth/register': 3,
  '/auth/refresh': 10,
  '/ai/': 20,
  '/shop/cutout': 60,
};
/** Ordinary endpoints share one bucket per IP; a home screen alone makes 10+ calls. */
export const RATE_LIMIT_DEFAULT = 600;

function ruleFor(path: string): string | null {
  for (const prefix of Object.keys(RATE_LIMIT_RULES)) {
    if (path === prefix || path.startsWith(prefix)) return prefix;
  }
  return null;
}

export function createRateLimiter(now: () => number = () => Date.now()) {
  const buckets = new Map<string, { count: number; resetAt: number }>();

  const middleware = (req: any, res: any, next: () => void) => {
    const ip = req.ip || req.connection?.remoteAddress || 'unknown';
    const rule = ruleFor(req.path);
    const limit = rule ? RATE_LIMIT_RULES[rule] : RATE_LIMIT_DEFAULT;
    const key = `${ip}:${rule ?? 'other'}`;
    const t = now();
    const entry = buckets.get(key) || { count: 0, resetAt: t + RATE_LIMIT_WINDOW_MS };
    if (t > entry.resetAt) {
      entry.count = 0;
      entry.resetAt = t + RATE_LIMIT_WINDOW_MS;
    }
    entry.count++;
    buckets.set(key, entry);
    if (entry.count > limit) {
      const retryAfter = Math.ceil((entry.resetAt - t) / 1000);
      res.set('Retry-After', String(retryAfter));
      return res.status(429).json({ error: 'Too many requests. Please slow down.', retryAfter });
    }
    res.set('X-RateLimit-Limit', String(limit));
    res.set('X-RateLimit-Remaining', String(Math.max(0, limit - entry.count)));
    next();
  };

  const sweep = () => {
    const t = now();
    for (const [k, e] of buckets.entries()) if (t > e.resetAt) buckets.delete(k);
  };

  return { middleware, sweep, size: () => buckets.size };
}
