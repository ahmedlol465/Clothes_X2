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

type CustomerOrder = {
  userId: string;
  status: string;
  total: number | string;
  currency?: string;
  createdAt: Date | string;
  orderNumber?: string | null;
  contact?: Record<string, any> | null;
  items?: Line[];
};

/** CRM view: one row per customer with contact details, order count, spend and last order. */
export function customerList(orders: CustomerOrder[], names: Record<string, string> = {}) {
  const byUser: Record<string, any> = {};
  for (const o of orders) {
    const c = (byUser[o.userId] ??= {
      userId: o.userId,
      name: names[o.userId] ?? null,
      phone: null,
      city: null,
      address: null,
      orders: 0,
      cancelled: 0,
      spent: 0,
      currency: o.currency ?? null,
      stores: new Set<string>(),
      lastOrderAt: null,
      lastOrderNumber: null,
      lastStatus: null,
    });
    c.orders += 1;
    if (o.status === 'cancelled') c.cancelled += 1;
    else c.spent += Number(o.total) || 0;
    for (const l of o.items ?? []) if (l.store) c.stores.add(`${l.store}`);
    const at = new Date(o.createdAt).getTime();
    if (!c.lastOrderAt || at > new Date(c.lastOrderAt).getTime()) {
      c.lastOrderAt = new Date(o.createdAt);
      c.lastOrderNumber = o.orderNumber ?? null;
      c.lastStatus = o.status;
      // The most recent order has the freshest contact details.
      c.name = o.contact?.name ?? c.name;
      c.phone = o.contact?.phone ?? c.phone;
      c.city = o.contact?.city ?? c.city;
      c.address = o.contact?.address ?? c.address;
    }
  }
  return Object.values(byUser)
    .map((c: any) => ({
      ...c,
      spent: Math.round(c.spent * 100) / 100,
      stores: [...c.stores],
    }))
    .sort((a, b) => new Date(b.lastOrderAt).getTime() - new Date(a.lastOrderAt).getTime());
}

/**
 * An order we can act on and count as sales: cash on delivery, or an online
 * order whose payment was confirmed. Unpaid online orders are not bought from
 * stores and are not revenue.
 */
export function isSettled(o: { paymentMethod?: string | null; paymentStatus?: string | null }): boolean {
  return (o.paymentMethod ?? 'cod') === 'cod' || o.paymentStatus === 'paid';
}
