import { WhopClient, WhopEnvironment } from '@whop/sdk';
import { Webhook } from 'standardwebhooks';

import {
  CreateSessionInput,
  PaymentOutcome,
  PaymentProvider,
  PaymentSession,
} from './payment-provider';

/** The slice of the Whop SDK we use, so tests can stand in for it. */
export interface WhopLike {
  checkoutConfigurations: {
    create(req: Record<string, unknown>): Promise<{ id: string; purchase_url?: string | null }>;
  };
}

/**
 * Whop hosted checkout. WHOP_ENVIRONMENT=sandbox (default) talks to
 * sandbox-api.whop.com; production needs WHOP_ENVIRONMENT=production.
 * Money is only recorded from the signed `payment.succeeded` webhook.
 */
export class WhopProvider implements PaymentProvider {
  readonly id = 'whop';
  readonly label = 'Whop (card)';

  constructor(
    private readonly env: NodeJS.ProcessEnv = process.env,
    private readonly clientFactory: () => WhopLike = () =>
      new WhopClient({
        token: env.WHOP_API_KEY as string,
        environment:
          env.WHOP_ENVIRONMENT === 'production' ? WhopEnvironment.Production : WhopEnvironment.Sandbox,
      }) as unknown as WhopLike,
  ) {}

  isConfigured() {
    return !!(this.env.WHOP_API_KEY && this.env.WHOP_WEBHOOK_SECRET);
  }

  async createSession(input: CreateSessionInput): Promise<PaymentSession> {
    const cfg = await this.clientFactory().checkoutConfigurations.create({
      ...(this.env.WHOP_COMPANY_ID ? { account_id: this.env.WHOP_COMPANY_ID } : {}),
      variant: {
        title: input.description.slice(0, 60),
        billing_type: 'one_time',
        initial_price: input.amountUsd,
        currency: 'usd',
        ...(this.env.WHOP_PRODUCT_ID ? { product_id: this.env.WHOP_PRODUCT_ID } : {}),
      },
      metadata: { orderId: input.orderId, orderNumber: input.orderNumber },
      redirect_url: input.returnUrl,
    });
    if (!cfg?.id || !cfg.purchase_url) throw new Error('Whop returned no checkout link');
    return { url: cfg.purchase_url, ref: cfg.id };
  }

  async parseWebhook(rawBody: string, headers: Record<string, string>): Promise<PaymentOutcome> {
    // Same check as the SDK's unwrapWebhook (Whop's key is the base64 of the ws_ string as given).
    // Throws unless the Standard Webhooks signature over the exact raw body is valid and fresh.
    const secret = this.env.WHOP_WEBHOOK_SECRET;
    if (!secret) throw new Error('webhook secret missing');
    const event: any = new Webhook(Buffer.from(secret, 'utf8').toString('base64')).verify(rawBody, headers);
    const d = event?.data ?? {};
    const orderId = `${d.metadata?.orderId ?? ''}`;
    const ref = `${d.checkout_configuration_id ?? ''}`;
    if (!orderId || !ref) return { kind: 'ignored' };
    if (event.type === 'payment.succeeded') {
      return { kind: 'paid', orderId, ref, amount: Number(d.total), currency: `${d.currency ?? ''}`.toUpperCase() };
    }
    if (event.type === 'payment.failed') return { kind: 'failed', orderId, ref };
    return { kind: 'ignored' };
  }

  /** Whop redirects the buyer here after checkout; settlement waits for the webhook. */
  async handleReturn(): Promise<PaymentOutcome> {
    return { kind: 'ignored' };
  }
}
