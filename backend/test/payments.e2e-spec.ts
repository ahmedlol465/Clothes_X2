import { INestApplication } from '@nestjs/common';
import { Test } from '@nestjs/testing';
import { getRepositoryToken } from '@nestjs/typeorm';
import request from 'supertest';
import { Webhook } from 'standardwebhooks';

import { ShopOrder } from '../src/database/entities/shopping.entity';
import { PaymentsController } from '../src/modules/payments/payments.controller';
import { PAYMENT_PROVIDERS } from '../src/modules/payments/payment-provider';
import { PAYMENTS_FX, PAYMENTS_SETTINGS, PaymentsService } from '../src/modules/payments/payments.service';
import { WhopProvider } from '../src/modules/payments/whop.provider';

/**
 * HTTP-level check of the webhook route: the raw body reaches the signature
 * check byte for byte, bad signatures get 400, a good one settles the order
 * once. Database and gateway are stand-ins; no network.
 */
describe('Payments webhook (e2e)', () => {
  const SECRET = 'ws_' + Buffer.from('0123456789abcdef0123456789abcdef').toString('base64');
  let app: INestApplication;
  const order: any = {
    id: 'o1', userId: 'u1', orderNumber: 'CX-1', status: 'new', total: 1812.5, currency: 'EGP',
    paymentStatus: 'pending', paymentMethod: 'whop', paymentProvider: 'whop', paymentRef: 'ch_1', amountUsd: 36.25,
  };

  beforeAll(async () => {
    const mod = await Test.createTestingModule({
      controllers: [PaymentsController],
      providers: [
        PaymentsService,
        { provide: getRepositoryToken(ShopOrder), useValue: { findOne: async () => order, find: async () => [], save: async (o: any) => o } },
        { provide: PAYMENT_PROVIDERS, useValue: [new WhopProvider({ WHOP_API_KEY: 'k', WHOP_WEBHOOK_SECRET: SECRET } as any)] },
        { provide: PAYMENTS_SETTINGS, useValue: { publicBaseUrl: 'https://a' } },
        { provide: PAYMENTS_FX, useValue: { chargeRate: async () => 50 } },
      ],
    }).compile();
    app = mod.createNestApplication({ rawBody: true });
    await app.init();
  });
  afterAll(async () => app.close());

  const body = JSON.stringify({ type: 'payment.succeeded', data: { id: 'pay_1', checkout_configuration_id: 'ch_1', total: 36.25, currency: 'usd', metadata: { orderId: 'o1' } } });
  const sign = (b: string) => {
    const t = new Date();
    return { 'webhook-id': 'm1', 'webhook-timestamp': `${Math.floor(t.getTime() / 1000)}`, 'webhook-signature': new Webhook(Buffer.from(SECRET).toString('base64')).sign('m1', t, b) };
  };

  it('rejects an unsigned or tampered webhook with 400 and leaves the order pending', async () => {
    await request(app.getHttpServer()).post('/payments/webhook/whop').set('content-type', 'application/json').send(body).expect(400);
    await request(app.getHttpServer()).post('/payments/webhook/whop').set('content-type', 'application/json').set(sign(body)).send(body.replace('36.25', '1')).expect(400);
    expect(order.paymentStatus).toBe('pending');
  });

  it('accepts a correctly signed webhook (raw body intact) and marks the order paid', async () => {
    await request(app.getHttpServer()).post('/payments/webhook/whop').set('content-type', 'application/json').set(sign(body)).send(body).expect(200);
    expect(order.paymentStatus).toBe('paid');
  });
});
