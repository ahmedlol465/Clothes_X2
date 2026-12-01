import { createRateLimiter } from './rate-limit';

function hit(mw: any, ip: string, path: string) {
  const res: any = { headers: {}, code: 200, set(k: string, v: string) { this.headers[k] = v; }, status(c: number) { this.code = c; return this; }, json() { return this; } };
  let passed = false;
  mw({ ip, path }, res, () => (passed = true));
  return { passed, res };
}

describe('rate limiter', () => {
  it('blocks the 6th login in a minute but not the 5th, per IP', () => {
    const t = 0;
    const { middleware } = createRateLimiter(() => t);
    for (let i = 0; i < 5; i++) expect(hit(middleware, '1.1.1.1', '/auth/login').passed).toBe(true);
    const sixth = hit(middleware, '1.1.1.1', '/auth/login');
    expect(sixth.passed).toBe(false);
    expect(sixth.res.code).toBe(429);
    expect(hit(middleware, '2.2.2.2', '/auth/login').passed).toBe(true);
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
