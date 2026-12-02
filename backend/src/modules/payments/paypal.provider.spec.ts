import { PayPalProvider } from './paypal.provider';

const env = { PAYPAL_CLIENT_ID: 'id', PAYPAL_CLIENT_SECRET: 'sec', PAYPAL_WEBHOOK_ID: 'WH1' } as any;
const reply = (body: unknown, ok = true, status = 200) => ({ ok, status, json: async () => body }) as any;

function make(routes: Record<string, any>) {
  const calls: any[] = [];
  const http: any = async (url: string, init: any) => {
    const path = url.replace('https://api-m.sandbox.paypal.com', '');
    calls.push({ path, init });
    const r = routes[path];
    return typeof r === 'function' ? r(init) : r;
  };
  return { p: new PayPalProvider(env, http), calls };
}
const tok = reply({ access_token: 'T' });

describe('PayPalProvider', () => {
  it('is configured only with all three secrets', () => {
    expect(new PayPalProvider({ PAYPAL_CLIENT_ID: 'x' } as any).isConfigured()).toBe(false);
    expect(new PayPalProvider(env).isConfigured()).toBe(true);
  });

  it('creates a USD order with our order id and returns the approval link', async () => {
    const { p, calls } = make({
      '/v1/oauth2/token': tok,
      '/v2/checkout/orders': reply({ id: 'PP1', links: [{ rel: 'self', href: 'x' }, { rel: 'payer-action', href: 'https://sandbox.paypal.com/pay' }] }),
    });
    const s = await p.createSession({ orderId: 'o1', orderNumber: 'CX-1', amountUsd: 36.25, description: 'd', returnUrl: 'https://a/r', cancelUrl: 'https://a/c' });
    expect(s).toEqual({ url: 'https://sandbox.paypal.com/pay', ref: 'PP1' });
    const body = JSON.parse(calls[1].init.body);
    expect(body.purchase_units[0].amount).toEqual({ currency_code: 'USD', value: '36.25' });
    expect(body.purchase_units[0].custom_id).toBe('o1');
    expect(body.intent).toBe('CAPTURE');
  });

  const webhookEvent = {
    event_type: 'PAYMENT.CAPTURE.COMPLETED',
    resource: { status: 'COMPLETED', custom_id: 'o1', amount: { value: '36.25', currency_code: 'USD' }, supplementary_data: { related_ids: { order_id: 'PP1' } } },
  };
  const hdr = { 'paypal-auth-algo': 'a', 'paypal-cert-url': 'c', 'paypal-transmission-id': 'i', 'paypal-transmission-sig': 's', 'paypal-transmission-time': 't' };

  it('accepts a webhook PayPal itself verifies', async () => {
    const { p, calls } = make({
      '/v1/oauth2/token': tok,
      '/v1/notifications/verify-webhook-signature': reply({ verification_status: 'SUCCESS' }),
    });
    const out = await p.parseWebhook(JSON.stringify(webhookEvent), hdr);
    expect(out).toEqual({ kind: 'paid', orderId: 'o1', ref: 'PP1', amount: 36.25, currency: 'USD' });
    expect(JSON.parse(calls[1].init.body).webhook_id).toBe('WH1');
  });

  it('rejects a webhook that fails verification', async () => {
    const { p } = make({
      '/v1/oauth2/token': tok,
      '/v1/notifications/verify-webhook-signature': reply({ verification_status: 'FAILURE' }),
    });
    await expect(p.parseWebhook(JSON.stringify(webhookEvent), hdr)).rejects.toThrow('signature');
  });

  it('captures on buyer return and reports the captured amount', async () => {
    const { p } = make({
      '/v1/oauth2/token': tok,
      '/v2/checkout/orders/PP1/capture': reply({
        id: 'PP1',
        purchase_units: [{ custom_id: 'o1', payments: { captures: [{ status: 'COMPLETED', amount: { value: '36.25', currency_code: 'USD' } }] } }],
      }),
    });
    expect(await p.handleReturn({ token: 'PP1' })).toEqual({ kind: 'paid', orderId: 'o1', ref: 'PP1', amount: 36.25, currency: 'USD' });
  });

  it('ignores a pending capture', async () => {
    const { p } = make({
      '/v1/oauth2/token': tok,
      '/v2/checkout/orders/PP1/capture': reply({ id: 'PP1', purchase_units: [{ custom_id: 'o1', payments: { captures: [{ status: 'PENDING', amount: { value: '1', currency_code: 'USD' } }] } }] }),
    });
    expect(await p.handleReturn({ token: 'PP1' })).toEqual({ kind: 'ignored' });
  });
});
