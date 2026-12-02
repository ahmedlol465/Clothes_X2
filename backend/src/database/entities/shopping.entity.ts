import {
  Column,
  CreateDateColumn,
  Entity,
  Index,
  JoinColumn,
  ManyToOne,
  PrimaryGeneratedColumn,
  UpdateDateColumn,
} from 'typeorm';

/** Section 4.14 Smart Shopping - a candidate product for the user. */
@Entity('shopping_items')
export class ShoppingItem {
  @PrimaryGeneratedColumn('uuid')
  id: string;

  @Column({ length: 200 })
  name: string;

  @Column({ length: 40 })
  category: string;

  @Column({ length: 255, nullable: true })
  imageUrl: string | null;

  @Column({
    type: 'decimal',
    precision: 10,
    scale: 2,
    transformer: {
      to: (value: number | null) => value === null ? null : value,
      from: (value: string | null) => value === null ? null : Number(value),
    },
  })
  price: number;

  @Column({ length: 3, default: 'USD' })
  currency: string;

  @Column({ length: 120, nullable: true })
  brand: string | null;

  /** Store this product comes from ('Demo Store' for seed data, a real
   * store name for scraped rows). */
  @Column({ length: 80, default: 'Demo Store' })
  store: string;

  /** Where the row came from: 'seed' for bundled demo data, 'scraper' for
   * store scrapers. Lets the UI label demo data honestly. */
  @Column({ length: 20, default: 'seed' })
  source: string;

  /** The store's own product id/sku, unique per store for scraper upserts. */
  @Index()
  @Column({ length: 120, nullable: true })
  externalId: string | null;

  @Column({ length: 60, nullable: true })
  color: string | null;

  @Column({ length: 60, nullable: true })
  style: string | null;

  @Column({ length: 40, nullable: true })
  season: string | null;

  @Column({ type: 'json', nullable: true })
  sizes: string[] | null;

  @Column({ default: true })
  inStock: boolean;

  /** Pre-discount price when the item is on sale; null when full price. */
  @Column({
    type: 'decimal',
    precision: 10,
    scale: 2,
    nullable: true,
    transformer: {
      to: (value: number | null) => value === null ? null : value,
      from: (value: string | null) => value === null ? null : Number(value),
    },
  })
  originalPrice: number | null;

  /** When a scraper last refreshed this row; null for seed data. */
  @Column({ type: 'datetime', nullable: true })
  scrapedAt: Date | null;

  @Column({ length: 255, nullable: true })
  productUrl: string | null;

  /** How many outfits in the user's wardrobe this would complete. */
  @Column({ type: 'int', default: 0 })
  completesOutfits: number;

  @Column({ type: 'float', default: 0 })
  compatibilityScore: number;

  @Column({ type: 'text', nullable: true })
  reason: string | null;

  @Column({ type: 'json', default: () => "('[]')" })
  compatibleColors: string[];

  @Column({ type: 'json', nullable: true })
  gapTags: string[] | null;

  @Column({ default: false })
  beforeYouBuyVerified: boolean;

  @CreateDateColumn()
  createdAt: Date;

  @UpdateDateColumn()
  updatedAt: Date;
}

/** Section 7 entity `WishlistItem`. */
@Entity('wishlist_items')
@Index(['userId', 'productUrl'], { unique: true })
export class WishlistItem {
  @PrimaryGeneratedColumn('uuid')
  id: string;

  @Index()
  @Column()
  userId: string;

  @Index()
  @Column({ nullable: true })
  shoppingItemId: string | null;

  @ManyToOne(() => ShoppingItem, { nullable: true, onDelete: 'SET NULL' })
  @JoinColumn({ name: 'shoppingItemId' })
  shoppingItem: ShoppingItem | null;

  @Column({ length: 200 })
  name: string;

  @Column({ length: 40, nullable: true })
  category: string | null;

  @Column({ length: 255, nullable: true })
  imageUrl: string | null;

  @Column({
    type: 'decimal',
    precision: 10,
    scale: 2,
    nullable: true,
    transformer: {
      to: (value: number | null) => value === null ? null : value,
      from: (value: string | null) => value === null ? null : Number(value),
    },
  })
  price: number | null;

  @Column({ length: 255, nullable: true })
  productUrl: string | null;

  @Column({
    type: 'decimal',
    precision: 10,
    scale: 2,
    nullable: true,
    transformer: {
      to: (value: number | null) => value === null ? null : value,
      from: (value: string | null) => value === null ? null : Number(value),
    },
  })
  lowestPrice: number | null;

  @Column({
    type: 'decimal',
    precision: 10,
    scale: 2,
    nullable: true,
    transformer: {
      to: (value: number | null) => value === null ? null : value,
      from: (value: string | null) => value === null ? null : Number(value),
    },
  })
  targetPrice: number | null;

  @Column({ default: false })
  priceAlertEnabled: boolean;

  @Column({ length: 20, default: 'active' })
  status: string;

  @Column({ type: 'text', nullable: true })
  note: string | null;

  @CreateDateColumn()
  createdAt: Date;

  @UpdateDateColumn()
  updatedAt: Date;
}

/** Section 7 entity `Purchase` - feeds cost-per-wear analytics. */
@Entity('purchases')
export class Purchase {
  @PrimaryGeneratedColumn('uuid')
  id: string;

  @Index()
  @Column()
  userId: string;

  @Index()
  @Column({ nullable: true })
  wardrobeItemId: string | null;

  @Column({ length: 200 })
  itemName: string;

  @Column({
    type: 'decimal',
    precision: 10,
    scale: 2,
    transformer: {
      to: (value: number | null) => value === null ? null : value,
      from: (value: string | null) => value === null ? null : Number(value),
    },
  })
  price: number;

  @Column({ length: 3, default: 'USD' })
  currency: string;

  @Column({ length: 120, nullable: true })
  brand: string | null;

  @Column({ length: 40, nullable: true })
  category: string | null;

  @Column({ type: 'date', nullable: true })
  purchasedOn: string | null;

  @Column({ type: 'text', nullable: true })
  purchasedOnRaw: string | null;

  @Column({ length: 120, nullable: true })
  store: string | null;

  @Column({ length: 255, nullable: true })
  receiptImageUrl: string | null;

  @CreateDateColumn()
  createdAt: Date;

  @UpdateDateColumn()
  updatedAt: Date;
}

@Entity('shop_orders')
export class ShopOrder {
  @PrimaryGeneratedColumn('uuid')
  id: string;

  @Index()
  @Column()
  userId: string;

  /** Line snapshots: [{shoppingItemId, name, qty, price, currency, imageUrl, store}] */
  @Column({ type: 'json' })
  items: Array<Record<string, unknown>>;

  @Column({
    type: 'decimal',
    precision: 10,
    scale: 2,
    transformer: {
      to: (value: number | null) => (value === null ? null : value),
      from: (value: string | null) => (value === null ? null : Number(value)),
    },
  })
  total: number;

  @Column({ length: 3, default: 'USD' })
  currency: string;

  /** new -> confirmed -> shipped -> delivered, or cancelled. Old rows say "simulated". */
  @Column({ length: 20, default: 'new' })
  status: string;

  /** Human-readable number shown to the customer, e.g. CX-20261130-4821. */
  @Index()
  @Column({ type: 'varchar', length: 24, nullable: true })
  orderNumber: string | null;

  /** cod = cash on delivery; card = test-mode gateway (added separately). */
  @Column({ length: 12, default: 'cod' })
  paymentMethod: string;

  /** unpaid | pending | paid | failed | mismatch | refunded */
  @Column({ length: 12, default: 'unpaid' })
  paymentStatus: string;

  /** Online gateway used for this order (paypal, whop), null for cash on delivery. */
  @Column({ type: 'varchar', length: 12, nullable: true })
  paymentProvider: string | null;

  /** The gateway's id for the payment attempt; webhooks must match it. */
  @Index()
  @Column({ type: 'varchar', length: 96, nullable: true })
  paymentRef: string | null;

  /** What the gateway was asked to charge, in USD. Webhook amounts are checked against it. */
  @Column({
    type: 'decimal',
    precision: 10,
    scale: 2,
    nullable: true,
    transformer: {
      to: (value: number | null) => (value === null ? null : value),
      from: (value: string | null) => (value === null ? null : Number(value)),
    },
  })
  amountUsd: number | null;

  /** EGP per USD actually used for amountUsd (market rate + 1 EGP). */
  @Column({
    type: 'decimal',
    precision: 12,
    scale: 4,
    nullable: true,
    transformer: {
      to: (value: number | null) => value,
      from: (value: string | null) => (value === null ? null : Number(value)),
    },
  })
  fxRate: number | null;

  @Column({ type: 'datetime', nullable: true })
  paidAt: Date | null;

  /** Delivery details entered at checkout: {name, phone, address}. */
  @Column({ type: 'json', nullable: true })
  contact: Record<string, unknown> | null;

  @CreateDateColumn()
  createdAt: Date;

  @UpdateDateColumn()
  updatedAt: Date;
}
