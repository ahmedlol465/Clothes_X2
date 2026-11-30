import { buyList, canMove } from './orders-summary';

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
});
