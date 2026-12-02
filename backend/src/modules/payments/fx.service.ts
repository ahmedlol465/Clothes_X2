import * as fs from 'fs';
import * as path from 'path';

export const FX_SOURCE = 'https://open.er-api.com/v6/latest/USD';
/** The charged rate is the market rate plus this many EGP (owner's rule). */
export const FX_MARKUP_EGP = 1;
const MIN_REFETCH_MS = 60 * 60 * 1000; // the API asks for at most hourly requests
const MAX_STALE_MS = 7 * 24 * 60 * 60 * 1000; // beyond this a remembered rate is not trusted

interface Cached {
  egpPerUsd: number; // market rate, no markup
  fetchedAt: number;
  nextUpdateAt: number;
}

/**
 * EGP per 1 USD from ExchangeRate-API's open endpoint (no key, daily data,
 * attribution required), cached; falls back to the last good rate for up to a
 * week and then fails closed (null = online payment unavailable).
 */
export class FxService {
  private cached: Cached | null = null;
  private lastTry = 0;
  private inflight: Promise<void> | null = null;

  constructor(
    private readonly http: typeof fetch = (u, i) => fetch(u, i),
    private readonly now: () => number = () => Date.now(),
    private readonly cacheFile: string | null = null,
  ) {
    this.load();
  }

  private load() {
    try {
      if (this.cacheFile && fs.existsSync(this.cacheFile)) {
        const c = JSON.parse(fs.readFileSync(this.cacheFile, 'utf8'));
        if (Number(c.egpPerUsd) > 0) this.cached = c;
      }
    } catch {
      /* a bad cache file is just no cache */
    }
  }

  private save() {
    try {
      if (this.cacheFile && this.cached) {
        fs.mkdirSync(path.dirname(this.cacheFile), { recursive: true });
        fs.writeFileSync(this.cacheFile, JSON.stringify(this.cached));
      }
    } catch {
      /* memory cache still works */
    }
  }

  private async refresh() {
    this.lastTry = this.now();
    try {
      const res = await this.http(FX_SOURCE, { signal: AbortSignal.timeout(8000) });
      if (!res.ok) throw new Error(`status ${res.status}`);
      const j: any = await res.json();
      const rate = Number(j?.rates?.EGP);
      if (j?.result !== 'success' || !Number.isFinite(rate) || rate < 1 || rate > 1000) {
        throw new Error('unexpected payload');
      }
      const next = Number(j.time_next_update_unix) * 1000;
      this.cached = {
        egpPerUsd: rate,
        fetchedAt: this.now(),
        nextUpdateAt: Number.isFinite(next) ? next : this.now() + 24 * 3600_000,
      };
      this.save();
    } catch {
      /* keep the last good rate */
    }
  }

  /** The market rate to use now, or null (fail closed). */
  async marketRate(): Promise<number | null> {
    const t = this.now();
    const fresh = this.cached && t < this.cached.nextUpdateAt;
    if (!fresh && t - this.lastTry >= MIN_REFETCH_MS) {
      this.inflight ??= this.refresh().finally(() => (this.inflight = null));
      await this.inflight;
    }
    if (this.cached && this.now() - this.cached.fetchedAt <= MAX_STALE_MS) return this.cached.egpPerUsd;
    return null;
  }

  /** What the buyer is charged at: market + 1 EGP per USD. Null when no trustworthy rate exists. */
  async chargeRate(): Promise<number | null> {
    const m = await this.marketRate();
    return m == null ? null : Math.round((m + FX_MARKUP_EGP) * 10000) / 10000;
  }
}
