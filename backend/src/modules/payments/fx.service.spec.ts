import { FxService } from './fx.service';

const ok = (rate: number, nextMs: number) =>
  ({ ok: true, status: 200, json: async () => ({ result: 'success', rates: { EGP: rate }, time_next_update_unix: Math.floor(nextMs / 1000) }) }) as any;
const HOUR = 3600_000;

describe('FxService', () => {
  it('charges market rate + 1 EGP and caches until the next update', async () => {
    let t = 1_000_000_000_000;
    const http = jest.fn(async () => ok(54.4, t + 12 * HOUR));
    const fx = new FxService(http as any, () => t);
    expect(await fx.chargeRate()).toBe(55.4);
    t += 6 * HOUR;
    await fx.chargeRate();
    expect(http).toHaveBeenCalledTimes(1);
    t += 7 * HOUR;
    await fx.chargeRate();
    expect(http).toHaveBeenCalledTimes(2);
  });

  it('keeps the last good rate when the API is down, and does not hammer it', async () => {
    let t = 1_000_000_000_000;
    let down = false;
    const http = jest.fn(async () => {
      if (down) throw new Error('offline');
      return ok(50, t + HOUR);
    });
    const fx = new FxService(http as any, () => t);
    await fx.chargeRate();
    down = true;
    t += 2 * HOUR;
    expect(await fx.chargeRate()).toBe(51);
    expect(http).toHaveBeenCalledTimes(2);
    t += 10 * 60_000;
    await fx.chargeRate();
    expect(http).toHaveBeenCalledTimes(2);
  });

  it('fails closed with no rate ever, with a bad payload, and after a week of staleness', async () => {
    let t = 1_000_000_000_000;
    const bad = new FxService((async () => ({ ok: true, json: async () => ({ result: 'error' }) })) as any, () => t);
    expect(await bad.chargeRate()).toBeNull();
    let down = false;
    const fx = new FxService((async () => { if (down) throw new Error('x'); return ok(50, t + HOUR); }) as any, () => t);
    expect(await fx.chargeRate()).toBe(51);
    down = true;
    t += 8 * 24 * HOUR;
    expect(await fx.chargeRate()).toBeNull();
  });
});
