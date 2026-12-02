/**
 * Shop pricing. The catalog stores each store's own price. The customer pays
 * that price plus a fixed markup (default 25%). Computed on the server only,
 * so a client can never set its own price.
 */
export const SHOP_MARKUP_PERCENT = (() => {
  const raw = Number(process.env.SHOP_MARKUP_PERCENT);
  return Number.isFinite(raw) && raw >= 0 && raw <= 300 ? raw : 25;
})();

/** Round to 2 decimals without float drift (1.005 -> 1.01). */
export function round2(n: number): number {
  return Math.round((n + Number.EPSILON) * 100) / 100;
}

/** Store price -> price the customer pays. */
export function customerPrice(storePrice: number, percent = SHOP_MARKUP_PERCENT): number {
  return round2((Number(storePrice) || 0) * (1 + percent / 100));
}

/** Customer-facing view of a catalog row: price is marked up, original kept. */
export function withMarkup<T extends { price?: any; originalPrice?: any }>(row: T, percent = SHOP_MARKUP_PERCENT) {
  const storePrice = Number(row.price) || 0;
  const was = row.originalPrice == null ? null : customerPrice(Number(row.originalPrice), percent);
  return { ...row, storePrice, price: customerPrice(storePrice, percent), originalPrice: was, markupPercent: percent };
}

/** CX-YYYYMMDD-NNNN. Not a secret and not guaranteed unique on its own; the id is the key. */
export function newOrderNumber(now = new Date()): string {
  const d = now.toISOString().slice(0, 10).replace(/-/g, '');
  return `CX-${d}-${Math.floor(1000 + Math.random() * 9000)}`;
}

/** A fresh order number that no existing order uses (a few tries, then a longer suffix). */
export async function uniqueOrderNumber(
  exists: (orderNumber: string) => Promise<boolean>,
  now = new Date(),
): Promise<string> {
  for (let i = 0; i < 5; i++) {
    const n = newOrderNumber(now);
    if (!(await exists(n))) return n;
  }
  const d = now.toISOString().slice(0, 10).replace(/-/g, '');
  return `CX-${d}-${Date.now().toString().slice(-6)}`;
}

/** ?limit= (1-100, default 100, the old fixed size) and ?offset= (>= 0) from a query object. */
export function pageParams(query: Record<string, any> | undefined): { limit: number; offset: number } {
  const limit = Math.floor(Number(query?.limit));
  const offset = Math.floor(Number(query?.offset));
  return {
    limit: Number.isFinite(limit) && limit >= 1 ? Math.min(100, limit) : 100,
    offset: Number.isFinite(offset) && offset >= 0 ? offset : 0,
  };
}
