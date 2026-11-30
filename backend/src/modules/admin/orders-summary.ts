export const ORDER_STATUSES = ['new', 'confirmed', 'shipped', 'delivered', 'cancelled'] as const;

/** Allowed moves for the admin. Cancelled and delivered are final. */
export const NEXT_STATUS: Record<string, string[]> = {
  new: ['confirmed', 'cancelled'],
  confirmed: ['shipped', 'cancelled'],
  shipped: ['delivered'],
  delivered: [],
  cancelled: [],
};

export const canMove = (from: string, to: string) =>
  (NEXT_STATUS[from] ?? []).includes(to);

type Line = Record<string, any>;
type OrderLike = { id: string; orderNumber: string | null; status: string; items: Line[] };

/** "What to buy where": one entry per store with its lines, store cost and customer revenue. */
export function buyList(orders: OrderLike[]) {
  const stores: Record<string, any> = {};
  for (const order of orders) {
    if (order.status === 'cancelled') continue;
    for (const line of order.items ?? []) {
      const store = `${line.store ?? 'unknown'}`;
      const qty = Number(line.qty) || 1;
      const entry = (stores[store] ??= { store, lines: [], storeCost: 0, customerTotal: 0 });
      entry.lines.push({
        orderId: order.id,
        orderNumber: order.orderNumber,
        name: line.name,
        qty,
        storePrice: Number(line.storePrice ?? line.price) || 0,
        productUrl: line.productUrl ?? null,
      });
      entry.storeCost += (Number(line.storePrice ?? line.price) || 0) * qty;
      entry.customerTotal += (Number(line.price) || 0) * qty;
    }
  }
  return Object.values(stores).map((e: any) => ({
    ...e,
    storeCost: Math.round(e.storeCost * 100) / 100,
    customerTotal: Math.round(e.customerTotal * 100) / 100,
    margin: Math.round((e.customerTotal - e.storeCost) * 100) / 100,
  }));
}
