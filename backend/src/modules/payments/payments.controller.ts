import {
  Body,
  Controller,
  Get,
  Param,
  Post,
  Query,
  Req,
  Res,
} from '@nestjs/common';
import { ApiBearerAuth, ApiTags } from '@nestjs/swagger';
import type { Request, Response } from 'express';

import { CurrentUser, Public } from '../../common/decorators/auth.decorators';
import { PaymentsService } from './payments.service';

const page = (ok: boolean) =>
  `<!doctype html><meta charset="utf-8"><meta name="viewport" content="width=device-width,initial-scale=1">` +
  `<body style="font-family:sans-serif;text-align:center;padding:48px 16px">` +
  `<h2>${ok ? 'Payment received' : 'Payment not completed'}</h2>` +
  `<p>${ok ? 'Thank you. You can return to the app now.' : 'No money was taken for this attempt. You can return to the app and try again or choose cash on delivery.'}</p></body>`;

@ApiTags('Payments')
@ApiBearerAuth()
@Controller('payments')
export class PaymentsController {
  constructor(private readonly payments: PaymentsService) {}

  @Get('methods')
  methods() {
    return this.payments.methods();
  }

  @Post('orders/:id/checkout')
  checkout(
    @CurrentUser('id') userId: string,
    @Param('id') id: string,
    @Body('provider') provider: string,
  ) {
    return this.payments.start(userId, id, `${provider ?? ''}`);
  }

  /** Gateways call this. Auth is the signature on the raw body, checked by the provider. */
  @Public()
  @Post('webhook/:provider')
  async webhook(
    @Param('provider') provider: string,
    @Req() req: Request & { rawBody?: Buffer },
    @Res() res: Response,
  ) {
    const raw = req.rawBody ? req.rawBody.toString('utf8') : '';
    const headers: Record<string, string> = {};
    for (const [k, v] of Object.entries(req.headers)) headers[k.toLowerCase()] = Array.isArray(v) ? v.join(',') : `${v ?? ''}`;
    await this.payments.webhook(provider, raw, headers);
    res.status(200).send('OK');
  }

  /** Where the gateway sends the buyer's browser afterwards. */
  @Public()
  @Get('return/:provider')
  async back(
    @Param('provider') provider: string,
    @Query() query: Record<string, string>,
    @Res() res: Response,
  ) {
    const result = await this.payments.buyerReturned(provider, query);
    res.status(200).type('html').send(page(result.paid));
  }
}
