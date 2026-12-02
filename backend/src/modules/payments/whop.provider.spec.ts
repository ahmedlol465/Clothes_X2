import { Webhook } from 'standardwebhooks';

import { WhopProvider } from './whop.provider';

const SECRET = 'ws_' + Buffer.from('0123456789abcdef0123456789abcdef').toString('base64');
const env = { WHOP_API_KEY: 'k', WHOP_WEBHOOK_SECRET: SECRET } as any;

function sign(body: string, secret = SECRET, ts = new Date()) {
  const wh = new Webhook(Buffer.from(secret, 'utf8').toString('base64'));
  const id = 'msg_1';
  return { 'webhook-id': id, 'webhook-timestamp': `${Math.floor(ts.getTime() / 1000)}`, 'webhook-signature': wh.sign(id, ts, body) };
}
const event = (type: string, over: any = {}) =>
  JSON.stringify({ type, data: { id: 'pay_1', checkout_configuration_id: 'ch_1', total: 36.25, currency: 'usd', metadata: { orderId: 'o1' }, ...over } });

describe('WhopProvider', () => {
  it('needs both secrets', () => {
    expect(new WhopProvider({ WHOP_API_KEY: 'k' } as any).isConfigured()).toBe(false);
    expect(new WhopProvider(env).isConfigured()).toBe(true);
  });

  it('creates a one-time USD checkout that carries our order id', async () => {
    const create = jest.fn(async () => ({ id: 'ch_1', purchase_url: 'https://whop.com/checkout/ch_1' }));
    const p = new WhopProvider(env, () => ({ checkoutConfigurations: { create } }));
    const s = await p.createSession({ orderId: 'o1', orderNumber: 'CX-1', amountUsd: 36.25, description: 'Order CX-1', returnUrl: 'https://a/r', cancelUrl: 'https://a/c' });
    expect(s).toEqual({ url: 'https://whop.com/checkout/ch_1', ref: 'ch_1' });
    const req: any = (create.mock.calls[0] as any[])[0];
    expect(req.variant).toMatchObject({ billing_type: 'one_time', initial_price: 36.25, currency: 'usd' });
    expect(req.metadata.orderId).toBe('o1');
    expect(req.redirect_url).toBe('https://a/r');
  });

  it('puts the inline plan under WHOP_PRODUCT_ID when set', async () => {
    const create = jest.fn(async () => ({ id: 'ch_1', purchase_url: 'u' }));
    const p = new WhopProvider({ ...env, WHOP_PRODUCT_ID: 'prod_x' }, () => ({ checkoutConfigurations: { create } }));
    await p.createSession({ orderId: 'o1', orderNumber: 'CX-1', amountUsd: 5, description: 'd', returnUrl: 'r', cancelUrl: 'c' });
    expect((create.mock.calls[0] as any[])[0].variant.product_id).toBe('prod_x');
  });

  it('accepts a correctly signed payment.succeeded', async () => {
    const body = event('payment.succeeded');
    const out = await new WhopProvider(env).parseWebhook(body, sign(body));
    expect(out).toEqual({ kind: 'paid', orderId: 'o1', ref: 'ch_1', amount: 36.25, currency: 'USD' });
  });

  it('rejects a wrong signature, a tampered body and a stale timestamp', async () => {
    const body = event('payment.succeeded');
    const p = new WhopProvider(env);
    const other = 'ws_' + Buffer.from('ffffffffffffffffffffffffffffffff').toString('base64');
    await expect(p.parseWebhook(body, sign(body, other))).rejects.toThrow();
    await expect(p.parseWebhook(body.replace('36.25', '1.00'), sign(body))).rejects.toThrow();
    await expect(p.parseWebhook(body, sign(body, SECRET, new Date(Date.now() - 3600_000)))).rejects.toThrow();
  });

  it('ignores other events', async () => {
    const body = event('membership.activated');
    expect(await new WhopProvider(env).parseWebhook(body, sign(body))).toEqual({ kind: 'ignored' });
  });
});
