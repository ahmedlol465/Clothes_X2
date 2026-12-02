import { isSettled, buyList, canMove, customerList } from './orders-summary';

describe('orders summary', () => {
  it('groups lines by store and skips cancelled orders', () => {
    const list = buyList([
      { id: '1', orderNumber: 'A', status: 'new', items: [
        { store: 'S1', name: 'x', qty: 2, price: 125, storePrice: 100 },
        { store: 'S2', name: 'y', qty: 1, price: 25, storePrice: 20 } ] },
      { id: '2', orderNumber: 'B', status: 'cancelled', items: [
        { store: 'S1', name: 'z', qty: 1, price: 125, storePrice: 100 } ] },
    ]);
    const s1 = list.find((e) => e.store === 'S1')!;
    expect(s1.storeCost).toBe(200);
    expect(s1.customerTotal).toBe(250);
    expect(s1.margin).toBe(50);
    expect(list).toHaveLength(2);
  });
  it('only allows forward status moves', () => {
    expect(canMove('new', 'confirmed')).toBe(true);
    expect(canMove('delivered', 'new')).toBe(false);
    expect(canMove('shipped', 'cancelled')).toBe(false);
  });

  it('builds one CRM row per customer with the latest contact details', () => {
    const rows = customerList([
      { userId: 'u1', status: 'delivered', total: 100, createdAt: '2026-11-01T10:00:00Z', orderNumber: 'A',
        contact: { name: 'Old', phone: '0100', city: 'Giza' }, items: [{ store: 'S1' }] },
      { userId: 'u1', status: 'new', total: 50, createdAt: '2026-11-20T10:00:00Z', orderNumber: 'B',
        contact: { name: 'Sara', phone: '01011112222', city: 'Cairo' }, items: [{ store: 'S2' }] },
      { userId: 'u2', status: 'cancelled', total: 70, createdAt: '2026-11-10T10:00:00Z', orderNumber: 'C', contact: null },
    ]);
    const u1 = rows.find((r) => r.userId === 'u1')!;
    expect(u1.orders).toBe(2);
    expect(u1.spent).toBe(150);
    expect(u1.name).toBe('Sara');
    expect(u1.city).toBe('Cairo');
    expect(u1.lastStatus).toBe('new');
    expect(u1.stores.sort()).toEqual(['S1', 'S2']);
    expect(rows.find((r) => r.userId === 'u2')!.spent).toBe(0);
    expect(rows[0].userId).toBe('u1');
  });
});

describe('isSettled', () => {
  it('counts cod and paid online orders only', () => {
    expect(isSettled({ paymentMethod: 'cod', paymentStatus: 'unpaid' })).toBe(true);
    expect(isSettled({ paymentMethod: 'whop', paymentStatus: 'paid' })).toBe(true);
    expect(isSettled({ paymentMethod: 'whop', paymentStatus: 'pending' })).toBe(false);
    expect(isSettled({ paymentMethod: 'paypal', paymentStatus: 'mismatch' })).toBe(false);
  });
});
