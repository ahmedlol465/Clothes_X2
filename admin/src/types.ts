export interface Product {
  id: string;
  name: string;
  price: number;
  originalPrice?: number | null;
  category?: string | null;
  store?: string | null;
  imageUrl?: string | null;
  color?: string | null;
  sizes: string[];
  inStock: boolean;
  reason?: string | null;
}

export interface ProductList {
  products: Product[];
  total: number;
  limit: number;
  offset: number;
}

export interface OrderItem {
  name?: string;
  store?: string;
  size?: string;
  quantity?: number;
}

export interface Order {
  id: string;
  orderNumber: string;
  status: string;
  total: number;
  currency: string;
  paymentMethod: string;
  paymentStatus: string;
  store?: string;
  contact?: { name?: string; phone?: string };
  items?: OrderItem[];
  createdAt?: string;
}

export interface OrderStats {
  orders: number;
  revenue: number;
  byStatus: Record<string, number>;
}

export interface Customer {
  name: string;
  phone?: string;
  address?: string;
  city?: string;
  orders: number;
  spent: number;
  currency?: string;
  lastOrderNumber?: string;
  lastStatus?: string;
}

export interface BuyLineItem {
  orderId: string;
  orderNumber: string;
  name: string;
  qty: number;
  storePrice: number;
  productUrl?: string | null;
}

export interface BuyLine {
  store: string;
  lines: BuyLineItem[];
  storeCost: number;
  margin: number;
  customerTotal: number;
}

export interface SessionUser {
  id: string;
  email?: string;
  name?: string;
  role?: string;
}
