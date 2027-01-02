import { BadRequestException, Injectable, NotFoundException } from '@nestjs/common';
import { InjectRepository } from '@nestjs/typeorm';
import { Repository } from 'typeorm';

import { ShoppingItem, ShopOrder } from '../../database/entities/shopping.entity';
import { CheckoutDto } from './dto/shop.dto';
import { customerPrice, round2, SHOP_MARKUP_PERCENT, uniqueOrderNumber } from './pricing';

/** Customer orders: checkout (server-side pricing), listing and cancelling. Payment lives in PaymentsModule. */
@Injectable()
export class OrdersService {
  constructor(
    @InjectRepository(ShoppingItem)
    private readonly productRepo: Repository<ShoppingItem>,
    @InjectRepository(ShopOrder)
    private readonly orderRepo: Repository<ShopOrder>,
  ) {}

  /**
   * Simulated checkout: prices are re-read from the catalog server-side
   * (client totals are never trusted) and the order is stored with status
   * "simulated" - no payment provider, no real charge.
   */
  async checkout(userId: string, dto: CheckoutDto) {
    const lines = Array.isArray(dto?.items) ? dto.items : [];
    if (!lines.length || lines.length > 20) {
      throw new BadRequestException('Checkout needs 1-20 items.');
    }
    const orderItems: Array<Record<string, unknown>> = [];
    let total = 0;
    let currency = 'USD';
    for (const line of lines) {
      const qty = Math.min(5, Math.max(1, Math.floor(Number(line?.qty) || 1)));
      const product = await this.productRepo.findOne({
        where: { id: `${line?.shoppingItemId ?? ''}` },
      });
      if (!product) {
        throw new BadRequestException(
          `Unknown product: ${`${line?.shoppingItemId ?? ''}`.slice(0, 40)}`,
        );
      }
      if ((product as any).inStock === false) {
        throw new BadRequestException(`${product.name} is out of stock.`);
      }
      const sizeList = Array.isArray((product as any).sizes)
        ? (product as any).sizes.map((v: unknown) => `${v}`)
        : [];
      let size: string | null = null;
      if (sizeList.length) {
        const asked = `${line?.size ?? ''}`.trim();
        if (!asked || !sizeList.includes(asked)) {
          throw new BadRequestException(
            `Pick a size for ${product.name} (${sizeList.join(', ')}).`,
          );
        }
        size = asked;
      }
      const storePrice = Number((product as any).price) || 0;
      const price = customerPrice(storePrice);
      currency = `${(product as any).currency || currency}`;
      total += price * qty;
      orderItems.push({
        shoppingItemId: product.id,
        name: product.name,
        qty,
        size,
        price,
        storePrice,
        markupPercent: SHOP_MARKUP_PERCENT,
        currency,
        imageUrl: (product as any).imageUrl ?? null,
        store: (product as any).store ?? null,
        productUrl: (product as any).productUrl ?? null,
      });
    }
    const contact: Record<string, unknown> = {};
    if (dto.name?.trim()) contact.name = dto.name.trim();
    if (dto.phone?.trim()) contact.phone = dto.phone.trim();
    if (dto.address?.trim()) contact.address = dto.address.trim();
    if (dto.city?.trim()) contact.city = dto.city.trim();
    // A real order needs someone to call and somewhere to deliver.
    const phoneDigits = `${contact.phone ?? ''}`.replace(/\D/g, '');
    if (!contact.name || phoneDigits.length < 8 || !contact.address) {
      throw new BadRequestException('Name, a valid phone number and an address are required.');
    }
    const order = await this.orderRepo.save(
      this.orderRepo.create({
        userId,
        items: orderItems,
        total: round2(total),
        currency,
        status: 'new',
        orderNumber: await uniqueOrderNumber(
          async (n) => (await this.orderRepo.count({ where: { orderNumber: n } })) > 0,
        ),
        paymentMethod: 'cod',
        paymentStatus: 'unpaid',
        contact: Object.keys(contact).length ? contact : null,
      }),
    );
    return { order: this.orderDto(order) };
  }

  /** The user's simulated orders, newest first. */
  async orders(userId: string) {
    const rows = await this.orderRepo.find({
      where: { userId },
      order: { createdAt: 'DESC' },
      take: 50,
    });
    return { orders: rows.map((row) => this.orderDto(row)), total: rows.length };
  }

  /** Customer cancels their own order while it is still new. */
  async cancelOrder(userId: string, id: string) {
    const order = await this.orderRepo.findOne({ where: { id, userId } });
    if (!order) throw new NotFoundException('Order not found.');
    if (order.status !== 'new') {
      throw new BadRequestException(`An order that is ${order.status} cannot be cancelled here.`);
    }
    if (order.paymentStatus === 'paid' && order.paymentMethod !== 'cod') {
      throw new BadRequestException(
        'This order is already paid online. Contact the store to cancel and get a refund.',
      );
    }
    order.status = 'cancelled';
    return { order: this.orderDto(await this.orderRepo.save(order)) };
  }

  private orderDto(order: ShopOrder) {
    return {
      id: order.id,
      orderNumber: order.orderNumber,
      paymentMethod: order.paymentMethod,
      paymentStatus: order.paymentStatus,
      items: order.items,
      total: Number(order.total),
      currency: order.currency,
      status: order.status,
      contact: order.contact,
      createdAt: order.createdAt,
      // When the status last moved: the app uses it to date a status update
      // instead of pretending it happened when the app was opened.
      updatedAt: order.updatedAt,
    };
  }
}
