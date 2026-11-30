import {
  CreateSessionInput,
  PaymentOutcome,
  PaymentProvider,
  PaymentSession,
} from './payment-provider';

type Fetch = typeof fetch;

/**
 * PayPal Orders v2 (hosted checkout on paypal.com). Sandbox by default;
 * set PAYPAL_ENV=live only with real credentials. Secrets stay on the server.
 */
export class PayPalProvider implements PaymentProvider {
  readonly id = 'paypal';
  readonly label = 'PayPal';

  constructor(
    private readonly env: NodeJS.ProcessEnv = process.env,
    private readonly http: Fetch = (url, init) => fetch(url, init),
  ) {}

  private get base() {
    return this.env.PAYPAL_ENV === 'live'
      ? 'https://api-m.paypal.com'
      : 'https://api-m.sandbox.paypal.com';
  }

  isConfigured() {
    return !!(this.env.PAYPAL_CLIENT_ID && this.env.PAYPAL_CLIENT_SECRET && this.env.PAYPAL_WEBHOOK_ID);
  }

  private async token(): Promise<string> {
    const basic = Buffer.from(`${this.env.PAYPAL_CLIENT_ID}:${this.env.PAYPAL_CLIENT_SECRET}`).toString('base64');
    const res = await this.http(`${this.base}/v1/oauth2/token`, {
      method: 'POST',
      headers: { Authorization: `Basic ${basic}`, 'Content-Type': 'application/x-www-form-urlencoded' },
      body: 'grant_type=client_credentials',
    });
    const json: any = await res.json().catch(() => ({}));
    if (!res.ok || !json.access_token) throw new Error(`PayPal auth failed (${res.status})`);
    return json.access_token;
  }

  private async api(path: string, body: unknown, requestId?: string): Promise<any> {
    const res = await this.http(`${this.base}${path}`, {
      method: 'POST',
      headers: {
        Authorization: `Bearer ${await this.token()}`,
        'Content-Type': 'application/json',
        ...(requestId ? { 'PayPal-Request-Id': requestId } : {}),
      },
      body: JSON.stringify(body ?? {}),
    });
    const json: any = await res.json().catch(() => ({}));
    if (!res.ok) throw new Error(`PayPal ${path} failed (${res.status}): ${json?.name ?? ''}`);
    return json;
  }

  async createSession(input: CreateSessionInput): Promise<PaymentSession> {
    const order = await this.api(
      '/v2/checkout/orders',
      {
        intent: 'CAPTURE',
        purchase_units: [
          {
            reference_id: input.orderNumber,
            custom_id: input.orderId,
            description: input.description,
            amount: { currency_code: 'USD', value: input.amountUsd.toFixed(2) },
          },
        ],
        payment_source: {
          paypal: {
            experience_context: {
              return_url: input.returnUrl,
              cancel_url: input.cancelUrl,
              user_action: 'PAY_NOW',
              shipping_preference: 'NO_SHIPPING',
            },
          },
        },
      },
      `cx-${input.orderId}-${input.amountUsd.toFixed(2)}`,
    );
    const link = (order.links ?? []).find((l: any) => l.rel === 'payer-action' || l.rel === 'approve');
    if (!order.id || !link?.href) throw new Error('PayPal returned no approval link');
    return { url: link.href, ref: order.id };
  }

  /** From a capture object (webhook resource or capture response). */
  private fromCapture(capture: any, orderRef: string, customId: string): PaymentOutcome {
    if (capture?.status === 'COMPLETED' && customId) {
      return {
        kind: 'paid',
        orderId: customId,
        ref: orderRef,
        amount: Number(capture.amount?.value),
        currency: `${capture.amount?.currency_code ?? ''}`,
      };
    }
    if (customId && ['DECLINED', 'FAILED'].includes(`${capture?.status}`)) {
      return { kind: 'failed', orderId: customId, ref: orderRef };
    }
    return { kind: 'ignored' };
  }

  async parseWebhook(rawBody: string, headers: Record<string, string>): Promise<PaymentOutcome> {
    const event = JSON.parse(rawBody);
    const verdict = await this.api('/v1/notifications/verify-webhook-signature', {
      auth_algo: headers['paypal-auth-algo'],
      cert_url: headers['paypal-cert-url'],
      transmission_id: headers['paypal-transmission-id'],
      transmission_sig: headers['paypal-transmission-sig'],
      transmission_time: headers['paypal-transmission-time'],
      webhook_id: this.env.PAYPAL_WEBHOOK_ID,
      webhook_event: event,
    });
    if (verdict.verification_status !== 'SUCCESS') throw new Error('signature not verified');
    if (event.event_type === 'PAYMENT.CAPTURE.COMPLETED' || event.event_type === 'PAYMENT.CAPTURE.DENIED') {
      const r = event.resource ?? {};
      const orderRef = r.supplementary_data?.related_ids?.order_id ?? '';
      const outcome = this.fromCapture(
        event.event_type === 'PAYMENT.CAPTURE.DENIED' ? { ...r, status: 'DECLINED' } : r,
        orderRef,
        r.custom_id ?? '',
      );
      return outcome;
    }
    return { kind: 'ignored' };
  }

  /** Buyer approved on PayPal and came back: capture the order server-side. */
  async handleReturn(query: Record<string, string>): Promise<PaymentOutcome> {
    const ref = query.token;
    if (!ref) return { kind: 'ignored' };
    const done = await this.api(`/v2/checkout/orders/${encodeURIComponent(ref)}/capture`, {});
    const unit = done.purchase_units?.[0];
    const capture = unit?.payments?.captures?.[0];
    return this.fromCapture(capture, done.id ?? ref, unit?.custom_id ?? capture?.custom_id ?? '');
  }
}
