import {
  BadRequestException,
  Inject,
  Injectable,
  Logger,
  OnModuleDestroy,
  OnModuleInit,
  NotFoundException,
  ServiceUnavailableException,
} from '@nestjs/common';
import { InjectRepository } from '@nestjs/typeorm';
import { LessThan, Repository } from 'typeorm';

import { ShopOrder } from '../../database/entities/shopping.entity';
import { FxService } from './fx.service';
import { sameAmount, toUsd } from './amount';
import { PAYMENT_PROVIDERS, PaymentOutcome, PaymentProvider } from './payment-provider';

export interface PaymentsSettings {
  /** Public https base of this API as the gateway and the buyer's browser see it. */
  publicBaseUrl: string | null;
}
export const PAYMENTS_FX = 'PAYMENTS_FX';
export const PAYMENTS_SETTINGS = 'PAYMENTS_SETTINGS';

/** An online payment left pending this long is given up on (gateway sessions are short-lived). */
export const PENDING_PAYMENT_TTL_MS = 24 * 60 * 60 * 1000;

@Injectable()
export class PaymentsService implements OnModuleInit, OnModuleDestroy {
  private timer?: NodeJS.Timeout;

  private readonly log = new Logger('Payments');

  constructor(
    @InjectRepository(ShopOrder) private readonly orders: Repository<ShopOrder>,
    @Inject(PAYMENT_PROVIDERS) private readonly providers: PaymentProvider[],
    @Inject(PAYMENTS_SETTINGS) private readonly settings: PaymentsSettings,
    @Inject(PAYMENTS_FX) private readonly fx: FxService,
  ) {}

  onModuleInit() {
    this.timer = setInterval(() => void this.expireStale().catch(() => undefined), 60 * 60 * 1000);
    this.timer.unref();
  }

  onModuleDestroy() {
    if (this.timer) clearInterval(this.timer);
  }

  /**
   * Online orders still waiting for payment after the TTL are cancelled so they
   * don't linger as "new". A payment that arrives later is flagged refund_due,
   * never silently accepted. Cash on delivery orders are untouched.
   */
  async expireStale(now = Date.now()): Promise<number> {
    const stale = await this.orders.find({
      where: { paymentStatus: 'pending', updatedAt: LessThan(new Date(now - PENDING_PAYMENT_TTL_MS)) },
      take: 200,
    });
    for (const o of stale) {
      o.paymentStatus = 'expired';
      if (o.status === 'new') o.status = 'cancelled';
      await this.orders.save(o);
    }
    return stale.length;
  }

  private provider(id: string): PaymentProvider {
    const p = this.providers.find((x) => x.id === id);
    if (!p || !p.isConfigured()) throw new NotFoundException('Unknown payment method.');
    return p;
  }

  /** Methods the app may offer. Cash on delivery is always there. */
  async methods() {
    const rate = await this.fx.chargeRate();
    return {
      methods: [
        { id: 'cod', label: 'Cash on delivery' },
        ...this.providers
          .filter((p) => p.isConfigured() && this.settings.publicBaseUrl && rate)
          .map((p) => ({ id: p.id, label: p.label })),
      ],
    };
  }

  /** Start an online payment for one of the user's own unpaid orders. */
  async start(userId: string, orderId: string, providerId: string) {
    const provider = this.provider(providerId);
    const base = this.settings.publicBaseUrl;
    if (!base) throw new ServiceUnavailableException('Online payment is not configured.');
    const order = await this.orders.findOne({ where: { id: orderId, userId } });
    if (!order) throw new NotFoundException('Order not found.');
    if (order.status === 'cancelled') throw new BadRequestException('This order is cancelled.');
    if (order.paymentStatus === 'paid') throw new BadRequestException('This order is already paid.');

    const rate = await this.fx.chargeRate();
    const amountUsd = toUsd(Number(order.total), order.currency, rate);
    const session = await provider.createSession({
      orderId: order.id,
      orderNumber: order.orderNumber ?? order.id,
      amountUsd,
      description: `Order ${order.orderNumber ?? order.id}`,
      returnUrl: `${base}/api/payments/return/${provider.id}`,
      cancelUrl: `${base}/api/payments/return/${provider.id}?cancelled=1&orderId=${order.id}`,
    });
    order.paymentMethod = provider.id;
    order.paymentProvider = provider.id;
    order.paymentRef = session.ref;
    order.amountUsd = amountUsd;
    order.fxRate = rate;
    order.paymentStatus = 'pending';
    await this.orders.save(order);
    return { url: session.url, provider: provider.id, amountUsd };
  }

  /** A signed webhook from the gateway. Throws (400) when the signature is not genuine. */
  async webhook(providerId: string, rawBody: string, headers: Record<string, string>) {
    const provider = this.provider(providerId);
    let outcome: PaymentOutcome;
    try {
      outcome = await provider.parseWebhook(rawBody, headers);
    } catch (e) {
      this.log.warn(`Rejected ${providerId} webhook: ${(e as Error).message}`);
      throw new BadRequestException('Invalid webhook.');
    }
    return this.apply(providerId, outcome);
  }

  /** The buyer's browser came back. Gateways that need a capture do it here. */
  async buyerReturned(providerId: string, query: Record<string, string>) {
    const provider = this.provider(providerId);
    if (query.cancelled || !provider.handleReturn) return { paid: false };
    try {
      return await this.apply(providerId, await provider.handleReturn(query));
    } catch (e) {
      this.log.warn(`${providerId} return failed: ${(e as Error).message}`);
      return { paid: false };
    }
  }

  /** Never trusts the gateway's words alone: order id, reference and amount must match our own record. */
  private async apply(providerId: string, outcome: PaymentOutcome) {
    if (outcome.kind === 'ignored') return { paid: false };
    const order = await this.orders.findOne({ where: { id: outcome.orderId } });
    if (!order || order.paymentProvider !== providerId || order.paymentRef !== outcome.ref) {
      this.log.warn(`${providerId}: no matching order for ${outcome.orderId}`);
      return { paid: false };
    }
    if (order.paymentStatus === 'paid' || order.paymentStatus === 'refund_due') return { paid: true };
    if (outcome.kind === 'failed') {
      order.paymentStatus = 'failed';
      await this.orders.save(order);
      return { paid: false };
    }
    if (
      `${outcome.currency}`.toUpperCase() !== 'USD' ||
      order.amountUsd == null ||
      !sameAmount(Number(outcome.amount), Number(order.amountUsd))
    ) {
      this.log.error(
        `${providerId}: amount mismatch on ${order.orderNumber}: got ${outcome.amount} ${outcome.currency}, expected ${order.amountUsd} USD`,
      );
      order.paymentStatus = 'mismatch';
      await this.orders.save(order);
      return { paid: false };
    }
    // Money arrived for an order that was cancelled meanwhile: keep the fact, flag a refund.
    order.paymentStatus = order.status === 'cancelled' ? 'refund_due' : 'paid';
    order.paidAt = new Date();
    await this.orders.save(order);
    return { paid: true };
  }
}
