import { createRateLimiter } from './rate-limit';

function hit(mw: any, ip: string, path: string, statusCode = 200) {
  const res: any = {
    headers: {},
    code: 200,
    statusCode,
    _finish: null,
    set(k: string, v: string) {
      this.headers[k] = v;
    },
    on(event: string, cb: () => void) {
      if (event === 'finish') this._finish = cb;
    },
    status(c: number) {
      this.code = c;
      return this;
    },
    json() {
      return this;
    },
  };
  let passed = false;
  mw({ ip, path }, res, () => (passed = true));
  // The response finishes after the handler runs: that is when a failure is counted.
  if (res._finish) res._finish();
  return { passed, res };
}

describe('rate limiter', () => {
  it('does not count successful sign-ins, only failed ones, per IP', () => {
    const t = 0;
    const { middleware } = createRateLimiter(() => t);
    // Signing in and out repeatedly in front of someone must never lock the account.
    for (let i = 0; i < 25; i++) {
      expect(hit(middleware, '1.1.1.1', '/auth/login', 200).passed).toBe(true);
    }
    // Wrong passwords still cost an attempt: 10 failures fill the minute.
    for (let i = 0; i < 10; i++) {
      expect(hit(middleware, '1.1.1.1', '/auth/login', 401).passed).toBe(true);
    }
    const blocked = hit(middleware, '1.1.1.1', '/auth/login', 200);
    expect(blocked.passed).toBe(false);
    expect(blocked.res.code).toBe(429);
    expect(Number(blocked.res.headers['Retry-After'])).toBeLessThanOrEqual(60);
    // A different address has its own bucket.
    expect(hit(middleware, '2.2.2.2', '/auth/login', 200).passed).toBe(true);
    // And the window clears.
    t += 61_000;
    expect(hit(middleware, '1.1.1.1', '/auth/login', 200).passed).toBe(true);
  });

  it('matches rules under the /api prefix the app is served from', () => {
    const t = 0;
    const { middleware } = createRateLimiter(() => t);
    for (let i = 0; i < 10; i++) {
      expect(hit(middleware, '1.1.1.1', '/api/auth/login', 401).passed).toBe(true);
    }
    const blocked = hit(middleware, '1.1.1.1', '/api/auth/login', 200);
    expect(blocked.passed).toBe(false);
    expect(blocked.res.code).toBe(429);
    expect(blocked.res.headers['X-RateLimit-Limit']).toBe('10');
  });

  it('limits the public cutout endpoint to 60/min and resets after the window', () => {
    let t = 0;
    const { middleware } = createRateLimiter(() => t);
    for (let i = 0; i < 60; i++) hit(middleware, '1.1.1.1', '/shop/cutout');
    expect(hit(middleware, '1.1.1.1', '/shop/cutout').passed).toBe(false);
    t += 61_000;
    expect(hit(middleware, '1.1.1.1', '/shop/cutout').passed).toBe(true);
  });

  it('keeps ordinary endpoints in their own roomy bucket and sweeps old entries', () => {
    let t = 0;
    const rl = createRateLimiter(() => t);
    for (let i = 0; i < 100; i++) expect(hit(rl.middleware, '1.1.1.1', '/shop/products').passed).toBe(true);
    t += 120_000;
    rl.sweep();
    expect(rl.size()).toBe(0);
  });
});
