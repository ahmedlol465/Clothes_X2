import { BadRequestException, Injectable, NotFoundException } from '@nestjs/common';
import { InjectRepository } from '@nestjs/typeorm';
import { Repository } from 'typeorm';

import { llm, retrieval } from '../../common/legacy/legacy-modules';
import { User } from '../../database/entities/identity.entity';
import { WardrobeItem } from '../../database/entities/wardrobe.entity';
import { Outfit } from '../../database/entities/outfit.entity';
import { CalendarEvent } from '../../database/entities/planner.entity';
import { OutfitFeedback } from '../../database/entities/outfit.entity';
import { AIUsage } from '../../database/entities/ai.entity';
import { ShopOrder, ShoppingItem } from '../../database/entities/shopping.entity';
import { pageParams } from '../shop/pricing';
import { AdminProductDto, UpdateAdminProductDto } from './dto/product.dto';
import { buyList, canMove, customerList, isSettled, ORDER_STATUSES } from './orders-summary';

const groupBy = (rows: any[], key: string) => {
  const out: Record<string, number> = {};
  for (const row of rows) out[row[key]] = (out[row[key]] || 0) + 1;
  return out;
};

const publicUser = (user: User) => {
  const { passwordHash, tokenVersion, ...rest } = user;
  return rest;
};

@Injectable()
export class AdminService {
  constructor(
    @InjectRepository(User)
    private readonly userRepo: Repository<User>,
    @InjectRepository(WardrobeItem)
    private readonly itemRepo: Repository<WardrobeItem>,
    @InjectRepository(Outfit)
    private readonly outfitRepo: Repository<Outfit>,
    @InjectRepository(CalendarEvent)
    private readonly eventRepo: Repository<CalendarEvent>,
    @InjectRepository(OutfitFeedback)
    private readonly feedbackRepo: Repository<OutfitFeedback>,
    @InjectRepository(AIUsage)
    private readonly usageRepo: Repository<AIUsage>,
    @InjectRepository(ShopOrder)
    private readonly orderRepo: Repository<ShopOrder>,
    @InjectRepository(ShoppingItem)
    private readonly productRepo: Repository<ShoppingItem>,
  ) {}

  private orderView(o: ShopOrder, userNames: Record<string, string> = {}) {
    return {
      id: o.id,
      orderNumber: o.orderNumber,
      status: o.status,
      paymentMethod: o.paymentMethod,
      paymentStatus: o.paymentStatus,
      paymentProvider: o.paymentProvider,
      amountUsd: o.amountUsd,
      fxRate: o.fxRate,
      paidAt: o.paidAt,
      total: o.total,
      currency: o.currency,
      contact: o.contact,
      customer: userNames[o.userId] ?? null,
      stores: [...new Set((o.items ?? []).map((l: any) => l.store ?? 'unknown'))],
      items: o.items,
      createdAt: o.createdAt,
    };
  }

  /** Orders, newest first. Filters: status, store (exact name). */
  async orders(status?: string, store?: string, payment?: string) {
    const all = await this.orderRepo.find({ order: { createdAt: 'DESC' }, take: 500 });
    const users = await this.userRepo.find({ select: { id: true, name: true } });
    const names: Record<string, string> = {};
    for (const u of users) names[u.id] = (u as any).name ?? '';
    const rows = all
      .filter((o) => !status || o.status === status)
      .filter((o) => !payment || o.paymentStatus === payment)
      .filter((o) => !store || (o.items ?? []).some((l: any) => l.store === store))
      .map((o) => this.orderView(o, names));
    return { count: rows.length, orders: rows };
  }

  async order(id: string) {
    const o = await this.orderRepo.findOne({ where: { id } });
    if (!o) throw new NotFoundException('Order not found');
    return this.orderView(o);
  }

  async setOrderStatus(id: string, status: string) {
    if (!(ORDER_STATUSES as readonly string[]).includes(status)) {
      throw new BadRequestException('Unknown status');
    }
    const o = await this.orderRepo.findOne({ where: { id } });
    if (!o) throw new NotFoundException('Order not found');
    if (!canMove(o.status, status)) {
      throw new BadRequestException(`Cannot move an order from ${o.status} to ${status}`);
    }
    o.status = status;
    // Cash on delivery is paid when the parcel is delivered.
    if (status === 'delivered' && o.paymentMethod === 'cod') o.paymentStatus = 'paid';
    // Cancelling an order the customer already paid online means money to give back.
    if (status === 'cancelled' && o.paymentMethod !== 'cod' && o.paymentStatus === 'paid') {
      o.paymentStatus = 'refund_due';
    }
    await this.orderRepo.save(o);
    return this.orderView(o);
  }

  /** Open orders grouped by source store: what to buy, store cost, customer total, margin. */
  async buyList() {
    const open = await this.orderRepo.find({ order: { createdAt: 'ASC' }, take: 500 });
    const active = open.filter(
      (o) => (o.status === 'new' || o.status === 'confirmed') && isSettled(o),
    );
    return { orders: active.length, stores: buyList(active) };
  }

  /** Small CRM: customers who ordered, with contact details, spend and last order. */
  async customers() {
    const all = await this.orderRepo.find({ order: { createdAt: 'DESC' }, take: 5000 });
    const users = await this.userRepo.find({ select: { id: true, name: true } });
    const names: Record<string, string> = {};
    for (const u of users) names[u.id] = (u as any).name ?? '';
    const rows = customerList(all as any, names);
    return { count: rows.length, customers: rows };
  }

  async orderStats() {
    const all = await this.orderRepo.find({ take: 5000 });
    const byStatus: Record<string, number> = {};
    let revenue = 0;
    for (const o of all) {
      byStatus[o.status] = (byStatus[o.status] || 0) + 1;
      if (o.status !== 'cancelled' && isSettled(o)) revenue += Number(o.total) || 0;
    }
    return {
      orders: all.length,
      byStatus,
      revenue: Math.round(revenue * 100) / 100,
      perStore: buyList(all).map(({ lines, ...rest }) => rest),
    };
  }

  /** Catalog products for the admin dashboard, newest first, with filters. */
  async products(query: Record<string, any>) {
    const qb = this.productRepo
      .createQueryBuilder('p')
      .orderBy('p.createdAt', 'DESC');
    const q = `${query?.q ?? ''}`.trim();
    const store = `${query?.store ?? ''}`.trim();
    const category = `${query?.category ?? ''}`.trim();
    if (q) qb.andWhere('p.name LIKE :q', { q: `%${q}%` });
    if (store) qb.andWhere('p.store = :store', { store });
    if (category) qb.andWhere('p.category = :category', { category });
    const { limit, offset } = pageParams(query);
    const [rows, total] = await qb.skip(offset).take(limit).getManyAndCount();
    return { products: rows, total, offset, limit };
  }

  /** Create a catalog product. source: "admin" marks hand-added rows. */
  async createProduct(dto: AdminProductDto) {
    const product = await this.productRepo.save(
      this.productRepo.create({
        ...dto,
        price: Number(dto.price),
        source: 'admin',
        inStock: dto.inStock ?? true,
        compatibilityScore: dto.compatibilityScore ?? 0.8,
      }),
    );
    return { product };
  }

  /** Edit any subset of a product's fields. */
  async updateProduct(id: string, dto: UpdateAdminProductDto) {
    const product = await this.productRepo.findOne({ where: { id } });
    if (!product) throw new NotFoundException('Product not found.');
    for (const [key, value] of Object.entries(dto)) {
      if (value !== undefined) (product as any)[key] = value;
    }
    await this.productRepo.save(product);
    return { product };
  }

  /** Remove a product from the catalog. Existing orders keep their snapshots. */
  async deleteProduct(id: string) {
    const product = await this.productRepo.findOne({ where: { id } });
    if (!product) throw new NotFoundException('Product not found.');
    await this.productRepo.remove(product);
    return { deleted: true, id };
  }

  async dashboard() {
    const [users] = await this.userRepo.findAndCount();
    const wardrobeItems = await this.itemRepo.count({
      where: { status: 'active' },
    });
    const [outfits] = await this.outfitRepo.findAndCount();
    const [events] = await this.eventRepo.findAndCount();
    const [feedbackCount] = await this.feedbackRepo.findAndCount();
    const [aiCalls] = await this.usageRepo.findAndCount();

    return {
      users,
      wardrobeItems,
      outfits,
      events,
      feedbackCount,
      aiCalls,
    };
  }

  async users() {
    const rows = await this.userRepo.find({
      select: {
        id: true, email: true, role: true, avatarUrl: true,
        onboardingCompleted: true, emailVerified: true, createdAt: true,
        updatedAt: true,
      },
      order: { createdAt: 'DESC' },
    });
    return { users: rows.map(publicUser) };
  }

  async aiPerformance() {
    const usage = await this.usageRepo.find({
      order: { createdAt: 'DESC' },
      take: 500,
    });
    const calls = usage.length;
    const avgMs = calls
      ? Math.round(usage.reduce((sum, row) => sum + (row.latencyMs || 0), 0) / calls)
      : 0;
    const tokens = usage.reduce(
      (acc, row) => {
        acc.prompt += Number((row as any).tokens) || 0;
        return acc;
      },
      { prompt: 0, completion: 0 },
    );

    return {
      totalCalls: calls,
      avgLatencyMs: avgMs,
      byEndpoint: groupBy(usage, 'endpoint'),
      tokens,
      llm: llm.status(),
    };
  }

  async reports() {
    const feedback = await this.feedbackRepo.find({
      order: { createdAt: 'DESC' },
      take: 50,
    });
    return { feedback };
  }

  async systemHealth() {
    return {
      status: 'ok',
      uptimeSec: Math.round(process.uptime()),
      database: {
        type: 'mysql',
        name: process.env.DB_NAME ?? 'smartwardrobe',
        sourceOfTruth: true,
      },
      llm: llm.status(),
      embeddings: await retrieval.status(),
      weather: {
        provider: 'open-meteo',
        keyless: true,
        keyConfigured: Boolean(process.env.WEATHER_KEY),
        cached: process.env.WEATHER_CITY || 'Cairo',
      },
      modules: {
        scoring: '11-factor + completeness gate',
        learning: 'style-memory (per-attribute, confidence weighted)',
        retrieval: 'two-stage, category balanced',
      },
      runtime: 'NestJS + TypeORM',
    };
  }
}
