/**
 * In-memory per-IP, per-endpoint limiter (single process, no extra dependency).
 * Stricter limits where abuse is costly: auth, AI, and the image cutout
 * (CPU-heavy and public).
 *
 * Sign-in is counted on FAILURE only. A successful sign-in proves the caller
 * knows the password, so it is not abuse — counting it locked people out of
 * their own account after a handful of sign-ins in a minute, and behind one
 * shared network address (a university NAT, a demo room, a phone hotspot) every
 * person's attempts land in the same per-IP bucket. A wrong password still
 * costs an attempt, so guessing is limited exactly as before.
 *
 * Limits are per IP and per endpoint. Override any of them with the env vars
 * below; there is no per-account counter, so a 429 never locks the account
 * itself, only that address for the rest of the one-minute window.
 */
export const RATE_LIMIT_WINDOW_MS = 60 * 1000;

function envLimit(name: string, fallback: number): number {
  const raw = Number.parseInt(String(process.env[name] ?? ''), 10);
  return Number.isFinite(raw) && raw > 0 ? raw : fallback;
}

export const RATE_LIMIT_RULES: Record<string, number> = {
  '/auth/login': envLimit('RATE_LIMIT_AUTH_LOGIN', 10),
  '/auth/register': envLimit('RATE_LIMIT_AUTH_REGISTER', 3),
  '/auth/refresh': envLimit('RATE_LIMIT_AUTH_REFRESH', 10),
  // Generous enough that a person tapping through the demo never sees a 429;
  // still stops a runaway client from spending on the model in a loop.
  '/ai/': envLimit('RATE_LIMIT_AI', 60),
  '/shop/cutout': envLimit('RATE_LIMIT_CUTOUT', 60),
};
/**
 * Ordinary endpoints share one bucket per IP. A Flutter web screen fires a
 * dozen calls, a preflight for each, and a chatty client polls: 600/min was
 * low enough that ordinary demo use could exhaust it, and the 429 then looked
 * like a CORS failure in the browser.
 */
export const RATE_LIMIT_DEFAULT = envLimit('RATE_LIMIT_DEFAULT', 3000);

/** Endpoints where only a failed response counts against the caller. */
const FAILURE_ONLY = new Set(['/auth/login']);

/**
 * The rules are written without the API prefix, but the limiter runs as Express
 * middleware, so `req.path` still carries it (`/api/auth/login`). Matching the
 * raw path silently missed every rule and left every endpoint on the 600/min
 * default — including sign-in.
 */
const API_PREFIX = `/${String(process.env.API_PREFIX ?? 'api').replace(/^\/+|\/+$/g, '')}`;

function withoutPrefix(path: string): string {
  if (API_PREFIX !== '/' && path.startsWith(`${API_PREFIX}/`)) {
    return path.slice(API_PREFIX.length);
  }
  return path;
}

function ruleFor(rawPath: string): string | null {
  const path = withoutPrefix(rawPath);
  for (const prefix of Object.keys(RATE_LIMIT_RULES)) {
    if (path === prefix || path.startsWith(prefix)) return prefix;
  }
  return null;
}

export function createRateLimiter(now: () => number = () => Date.now()) {
  const buckets = new Map<string, { count: number; resetAt: number }>();

  const middleware = (req: any, res: any, next: () => void) => {
    // A CORS preflight is the browser asking permission, not the app doing
    // work: counting it spends the budget twice for every real call.
    if (req.method === 'OPTIONS') return next();
    const ip = req.ip || req.connection?.remoteAddress || 'unknown';
    const rule = ruleFor(req.path);
    const limit = rule ? RATE_LIMIT_RULES[rule] : RATE_LIMIT_DEFAULT;
    const key = `${ip}:${rule ?? 'other'}`;
    const t = now();
    let entry = buckets.get(key);
    if (!entry || t > entry.resetAt) {
      entry = { count: 0, resetAt: t + RATE_LIMIT_WINDOW_MS };
      buckets.set(key, entry);
    }

    if (rule && FAILURE_ONLY.has(rule)) {
      if (entry.count >= limit) {
        const retryAfter = Math.ceil((entry.resetAt - t) / 1000);
        res.set('Retry-After', String(retryAfter));
        // The limit is reported on the refusal too, not only on the passes
        // before it, so a client can see what it hit.
        res.set('X-RateLimit-Limit', String(limit));
        res.set('X-RateLimit-Remaining', '0');
        return res.status(429).json({
          error: 'Too many failed sign-in attempts. Please try again in a few seconds.',
          retryAfter,
        });
      }
      res.set('X-RateLimit-Limit', String(limit));
      res.set('X-RateLimit-Remaining', String(Math.max(0, limit - entry.count)));
      // Count the attempt only once we know it failed.
      if (typeof res.on === 'function') {
        res.on('finish', () => {
          if (Number(res.statusCode) < 400) return;
          const current = buckets.get(key);
          if (current && now() <= current.resetAt) current.count += 1;
        });
      }
      return next();
    }

    entry.count++;
    buckets.set(key, entry);
    if (entry.count > limit) {
      const retryAfter = Math.ceil((entry.resetAt - t) / 1000);
      res.set('Retry-After', String(retryAfter));
      res.set('X-RateLimit-Limit', String(limit));
      res.set('X-RateLimit-Remaining', '0');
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
