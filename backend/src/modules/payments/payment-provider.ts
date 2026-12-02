/** What a gateway adapter must offer. The shop never talks to a gateway directly. */
export interface PaymentSession {
  /** Hosted checkout page the buyer is sent to. Card data never reaches our server. */
  url: string;
  /** The gateway's own id for this payment attempt (stored on the order). */
  ref: string;
}

export interface CreateSessionInput {
  orderId: string;
  orderNumber: string;
  amountUsd: number;
  description: string;
  returnUrl: string;
  cancelUrl: string;
}

/** The only things the service acts on. Everything is re-checked against our own order. */
export type PaymentOutcome =
  | { kind: 'paid'; orderId: string; ref: string; amount: number; currency: string }
  | { kind: 'failed'; orderId: string; ref: string }
  | { kind: 'ignored' };

export interface PaymentProvider {
  readonly id: string;
  readonly label: string;
  /** True only when every required secret is present in the environment. */
  isConfigured(): boolean;
  createSession(input: CreateSessionInput): Promise<PaymentSession>;
  /** Verify the signature on the raw body and return the outcome. Throws when it is not genuine. */
  parseWebhook(rawBody: string, headers: Record<string, string>): Promise<PaymentOutcome>;
  /** Optional: the buyer came back to us (e.g. PayPal needs a server-side capture). */
  handleReturn?(query: Record<string, string>): Promise<PaymentOutcome>;
}

export const PAYMENT_PROVIDERS = 'PAYMENT_PROVIDERS';
