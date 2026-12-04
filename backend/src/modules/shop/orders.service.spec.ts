import { BadRequestException } from '@nestjs/common';

import { OrdersService } from './orders.service';

const PRODUCT = {
  id: 'p1',
  name: 'Navy Blazer',
  price: 100,
  currency: 'EGP',
  inStock: true,
  sizes: ['S', 'M', 'L'],
  imageUrl: null,
  store: 'Demo Store',
  productUrl: null,
};

function makeService(product: any = PRODUCT) {
  const productRepo = { findOne: jest.fn().mockResolvedValue(product) };
  const orderRepo = {
    create: jest.fn((v) => v),
    save: jest.fn((v) => Promise.resolve({ id: 'o1', createdAt: new Date(), ...v })),
    count: jest.fn().mockResolvedValue(0),
  };
  const service = new OrdersService(productRepo as any, orderRepo as any);
  return { service, orderRepo };
}

const CONTACT = { name: 'Test', phone: '01000000000', address: 'Street 1', city: 'Cairo' };

describe('OrdersService.checkout sizes', () => {
  it('rejects a sized product with no size', async () => {
    const { service } = makeService();
    await expect(
      service.checkout('u1', { items: [{ shoppingItemId: 'p1', qty: 1 }], ...CONTACT } as any),
    ).rejects.toThrow(BadRequestException);
  });

  it('rejects a size the product does not have', async () => {
    const { service } = makeService();
    await expect(
      service.checkout('u1', {
        items: [{ shoppingItemId: 'p1', qty: 1, size: 'XXL' }],
        ...CONTACT,
      } as any),
    ).rejects.toThrow(/Pick a size/);
  });

  it('stores the size on the order line when valid', async () => {
    const { service, orderRepo } = makeService();
    const res = await service.checkout('u1', {
      items: [{ shoppingItemId: 'p1', qty: 1, size: 'M' }],
      ...CONTACT,
    } as any);
    expect(orderRepo.save).toHaveBeenCalledWith(
      expect.objectContaining({
        items: [expect.objectContaining({ size: 'M', name: 'Navy Blazer' })],
      }),
    );
    expect(res.order.items[0].size).toBe('M');
  });

  it('accepts no size for a product without a size list', async () => {
    const { service, orderRepo } = makeService({ ...PRODUCT, sizes: null });
    await service.checkout('u1', {
      items: [{ shoppingItemId: 'p1', qty: 2 }],
      ...CONTACT,
    } as any);
    expect(orderRepo.save).toHaveBeenCalledWith(
      expect.objectContaining({
        items: [expect.objectContaining({ size: null, qty: 2 })],
      }),
    );
  });
});
