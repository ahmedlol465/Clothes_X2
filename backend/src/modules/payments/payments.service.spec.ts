import { BadRequestException, NotFoundException, ServiceUnavailableException } from '@nestjs/common';

import { toUsd } from './amount';
import { PaymentOutcome, PaymentProvider } from './payment-provider';
import { FxService } from './fx.service';
import { PaymentsService } from './payments.service';

class Fake implements PaymentProvider {
  id = 'fake';
  label = 'Fake';
  outcome: PaymentOutcome = { kind: 'ignored' };
  badSignature = false;
  isConfigured() { return true; }
  async createSession() { return { url: 'https://pay.example/x', ref: 'REF1' }; }
  async parseWebhook() {
    if (this.badSignature) throw new Error('bad signature');
    return this.outcome;
  }
}

const makeOrder = (over: Record<string, unknown> = {}) => ({
  id: 'o1', userId: 'u1', orderNumber: 'CX-1', status: 'new', total: 1812.5, currency: 'EGP',
  paymentStatus: 'unpaid', paymentProvider: null, paymentRef: null, amountUsd: null, ...over,
});

function setup(order: any, provider = new Fake(), settings: any = { publicBaseUrl: 'https://api.example' }, rate: number | null = 50) {
  const fx: any = { chargeRate: async () => rate };
  const repo: any = {
    findOne: jest.fn(async ({ where }: any) => (where.id === order.id && (!where.userId || where.userId === order.userId) ? order : null)),
    save: jest.fn(async (o: any) => o),
  };
  return { svc: new PaymentsService(repo, [provider], settings, fx), provider, order };
}

describe('toUsd', () => {
  it('converts EGP with the configured rate and refuses without one', () => {
    expect(toUsd(1812.5, 'EGP', 50)).toBe(36.25);
    expect(toUsd(10, 'USD', null)).toBe(10);
    expect(() => toUsd(100, 'EGP', null)).toThrow(ServiceUnavailableException);
  });
});

describe('pending payments', () => {
  it('expires stale pending online orders, cancels them, and flags a late payment as refund due', async () => {
    const order: any = makeOrder({ paymentStatus: 'pending', paymentProvider: 'fake', paymentRef: 'REF1', amountUsd: 36.25, updatedAt: new Date(Date.now() - 25 * 3600_000) });
    const repo: any = {
      find: jest.fn(async () => (Date.now() - order.updatedAt.getTime() > 24 * 3600_000 && order.paymentStatus === 'pending' ? [order] : [])),
      findOne: jest.fn(async () => order),
      save: jest.fn(async (o: any) => o),
    };
    const provider = new Fake();
    const svc = new PaymentsService(repo, [provider], { publicBaseUrl: 'https://a' }, { chargeRate: async () => 50 } as any);
    expect(await svc.expireStale()).toBe(1);
    expect(order.paymentStatus).toBe('expired');
    expect(order.status).toBe('cancelled');
    // late payment: expired -> not matched as pending, but a paid event on a cancelled order is flagged
    order.paymentStatus = 'pending';
    provider.outcome = { kind: 'paid', orderId: 'o1', ref: 'REF1', amount: 36.25, currency: 'USD' };
    await svc.webhook('fake', '{}', {});
    expect(order.paymentStatus).toBe('refund_due');
  });
});

describe('PaymentsService', () => {
  it('fails closed when no rate is available', async () => {
    await expect(setup(makeOrder(), new Fake(), { publicBaseUrl: 'https://a' }, null).svc.start('u1', 'o1', 'fake')).rejects.toThrow(ServiceUnavailableException);
  });
  it('starts a payment: USD amount stored, order pending', async () => {
    const { svc, order } = setup(makeOrder());
    const res = await svc.start('u1', 'o1', 'fake');
    expect(res).toEqual({ url: 'https://pay.example/x', provider: 'fake', amountUsd: 36.25 });
    expect(order.paymentStatus).toBe('pending');
    expect(order.paymentRef).toBe('REF1');
    expect(order.fxRate).toBe(50);
  });
  it('does not let another user pay an order', async () => {
    await expect(setup(makeOrder()).svc.start('u2', 'o1', 'fake')).rejects.toThrow(NotFoundException);
  });
  it('refuses cancelled and paid orders and unknown methods', async () => {
    await expect(setup(makeOrder({ status: 'cancelled' })).svc.start('u1', 'o1', 'fake')).rejects.toThrow(BadRequestException);
    await expect(setup(makeOrder({ paymentStatus: 'paid' })).svc.start('u1', 'o1', 'fake')).rejects.toThrow(BadRequestException);
    await expect(setup(makeOrder()).svc.start('u1', 'o1', 'nope')).rejects.toThrow(NotFoundException);
  });
  it('marks paid only when order, reference and amount all match', async () => {
    const t = setup(makeOrder());
    await t.svc.start('u1', 'o1', 'fake');
    t.provider.outcome = { kind: 'paid', orderId: 'o1', ref: 'REF1', amount: 36.25, currency: 'USD' };
    await t.svc.webhook('fake', '{}', {});
    expect(t.order.paymentStatus).toBe('paid');
    expect(t.order.paidAt).toBeInstanceOf(Date);
  });
  it('flags a wrong amount or currency instead of paying', async () => {
    const t = setup(makeOrder());
    await t.svc.start('u1', 'o1', 'fake');
    t.provider.outcome = { kind: 'paid', orderId: 'o1', ref: 'REF1', amount: 1, currency: 'USD' };
    await t.svc.webhook('fake', '{}', {});
    expect(t.order.paymentStatus).toBe('mismatch');
    t.provider.outcome = { kind: 'paid', orderId: 'o1', ref: 'REF1', amount: 36.25, currency: 'EUR' };
    await t.svc.webhook('fake', '{}', {});
    expect(t.order.paymentStatus).toBe('mismatch');
  });
  it('ignores a wrong reference', async () => {
    const t = setup(makeOrder());
    await t.svc.start('u1', 'o1', 'fake');
    t.provider.outcome = { kind: 'paid', orderId: 'o1', ref: 'OTHER', amount: 36.25, currency: 'USD' };
    await t.svc.webhook('fake', '{}', {});
    expect(t.order.paymentStatus).toBe('pending');
  });
  it('rejects a webhook whose signature fails', async () => {
    const t = setup(makeOrder());
    t.provider.badSignature = true;
    await expect(t.svc.webhook('fake', '{}', {})).rejects.toThrow(BadRequestException);
  });
  it('is idempotent and a failed event never un-pays an order', async () => {
    const t = setup(makeOrder());
    await t.svc.start('u1', 'o1', 'fake');
    t.provider.outcome = { kind: 'paid', orderId: 'o1', ref: 'REF1', amount: 36.25, currency: 'USD' };
    await t.svc.webhook('fake', '{}', {});
    t.provider.outcome = { kind: 'failed', orderId: 'o1', ref: 'REF1' };
    await t.svc.webhook('fake', '{}', {});
    expect(t.order.paymentStatus).toBe('paid');
  });
  it('offers cod always, online methods only when configured and a rate exists', async () => {
    expect((await setup(makeOrder()).svc.methods()).methods.map((m) => m.id)).toEqual(['cod', 'fake']);
    expect((await setup(makeOrder(), new Fake(), { publicBaseUrl: null }).svc.methods()).methods.map((m) => m.id)).toEqual(['cod']);
    expect((await setup(makeOrder(), new Fake(), { publicBaseUrl: 'https://a' }, null).svc.methods()).methods.map((m) => m.id)).toEqual(['cod']);
  });
});
