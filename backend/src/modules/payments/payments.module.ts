import { Module } from '@nestjs/common';
import { TypeOrmModule } from '@nestjs/typeorm';

import { ShopOrder } from '../../database/entities';
import { PAYMENT_PROVIDERS, PaymentProvider } from './payment-provider';
import { PayPalProvider } from './paypal.provider';
import { WhopProvider } from './whop.provider';
import { PaymentsController } from './payments.controller';
import * as path from 'path';

import { STORAGE_DIR } from '../../common/storage/storage';
import { FxService } from './fx.service';
import { PAYMENTS_FX, PAYMENTS_SETTINGS, PaymentsService, PaymentsSettings } from './payments.service';

/** Add a gateway: write an adapter implementing PaymentProvider and list it here. */
const providerList = (): PaymentProvider[] => [new PayPalProvider(), new WhopProvider()];

@Module({
  imports: [TypeOrmModule.forFeature([ShopOrder])],
  controllers: [PaymentsController],
  providers: [
    PaymentsService,
    { provide: PAYMENT_PROVIDERS, useFactory: providerList },
    {
      provide: PAYMENTS_SETTINGS,
      useFactory: (): PaymentsSettings => ({
        publicBaseUrl: (process.env.PUBLIC_API_BASE_URL ?? '').replace(/\/+$/, '') || null,
      }),
    },
    {
      provide: PAYMENTS_FX,
      useFactory: () =>
        new FxService(undefined, undefined, path.join(STORAGE_DIR, 'fx-rate.json')),
    },
  ],
})
export class PaymentsModule {}
