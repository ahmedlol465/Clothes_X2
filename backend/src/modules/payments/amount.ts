import { ServiceUnavailableException } from '@nestjs/common';

const round2 = (n: number) => Math.round(n * 100) / 100;

/**
 * The amount charged in USD. The shop prices in EGP; the rate comes from the
 * environment (PAYMENT_EGP_PER_USD) and is never guessed: without it, online
 * payment is simply unavailable.
 */
export function toUsd(total: number, currency: string, egpPerUsd: number | null): number {
  const cur = `${currency}`.toUpperCase();
  if (cur === 'USD') return round2(total);
  if (cur === 'EGP' && egpPerUsd && egpPerUsd > 0) {
    const usd = round2(total / egpPerUsd);
    if (usd >= 0.5) return usd;
    throw new ServiceUnavailableException('Order total is too small for an online payment.');
  }
  throw new ServiceUnavailableException('Online payment is not configured.');
}

export const sameAmount = (a: number, b: number) => Math.abs(a - b) < 0.011;
