import { NotFoundException } from '@nestjs/common';

import { AdminService } from './admin.service';

function makeService(existing: any = null) {
  const saved: any[] = [];
  const productRepo = {
    create: jest.fn((v) => v),
    save: jest.fn((v) => {
      saved.push(v);
      return Promise.resolve({ id: existing?.id ?? 'new-1', ...v });
    }),
    findOne: jest.fn().mockResolvedValue(existing),
    remove: jest.fn().mockResolvedValue(undefined),
  };
  const nullRepo = () => ({} as any);
  const service = new AdminService(
    nullRepo(),
    nullRepo(),
    nullRepo(),
    nullRepo(),
    nullRepo(),
    nullRepo(),
    nullRepo(),
    productRepo as any,
  );
  return { service, productRepo, saved };
}

describe('AdminService products', () => {
  it('creates a product with source "admin" and defaults', async () => {
    const { service, saved } = makeService();
    const res = await service.createProduct({
      name: 'Navy Blazer',
      category: 'Jackets',
      price: 5250,
      sizes: ['M', 'L'],
    } as any);
    expect(saved[0]).toMatchObject({
      name: 'Navy Blazer',
      source: 'admin',
      inStock: true,
      compatibilityScore: 0.8,
      price: 5250,
    });
    expect(res.product.id).toBe('new-1');
  });

  it('updates only the fields sent', async () => {
    const { service, productRepo } = makeService({ id: 'p1', name: 'Old', price: 100, inStock: true });
    const res = await service.updateProduct('p1', { price: 150 } as any);
    expect(res.product).toMatchObject({ id: 'p1', name: 'Old', price: 150, inStock: true });
    expect(productRepo.save).toHaveBeenCalled();
  });

  it('update on a missing product 404s', async () => {
    const { service } = makeService(null);
    await expect(service.updateProduct('nope', { price: 1 } as any)).rejects.toThrow(NotFoundException);
  });

  it('deletes an existing product and 404s on a missing one', async () => {
    const { service, productRepo } = makeService({ id: 'p1', name: 'X' });
    await expect(service.deleteProduct('p1')).resolves.toEqual({ deleted: true, id: 'p1' });
    expect(productRepo.remove).toHaveBeenCalled();
    const { service: missing } = makeService(null);
    await expect(missing.deleteProduct('nope')).rejects.toThrow(NotFoundException);
  });
});
