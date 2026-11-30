import { customerPrice, newOrderNumber, round2, withMarkup } from './pricing';

describe('shop pricing', () => {
  it('adds 25% by default', () => {
    expect(customerPrice(100)).toBe(125);
    expect(customerPrice(799)).toBe(998.75);
  });
  it('rounds to 2 decimals without float drift', () => {
    expect(round2(1.005)).toBe(1.01);
    expect(customerPrice(19.99)).toBe(24.99);
  });
  it('treats bad input as 0', () => {
    expect(customerPrice(NaN as any)).toBe(0);
  });
  it('keeps the store price and marks up the sale price too', () => {
    const v = withMarkup({ price: 200, originalPrice: 240 });
    expect(v.storePrice).toBe(200);
    expect(v.price).toBe(250);
    expect(v.originalPrice).toBe(300);
    expect(v.markupPercent).toBe(25);
  });
  it('custom percent', () => {
    expect(customerPrice(100, 10)).toBe(110);
  });
});

describe('order number', () => {
  it('looks like CX-YYYYMMDD-NNNN', () => {
    expect(newOrderNumber(new Date('2026-11-30T10:00:00Z'))).toMatch(/^CX-20261130-\d{4}$/);
  });
});
