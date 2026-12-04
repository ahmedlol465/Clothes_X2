import { useCallback, useEffect, useState } from 'react';
import { api, ApiError } from '../api';
import type { Order } from '../types';

const STATUSES = ['new', 'confirmed', 'shipped', 'delivered', 'cancelled'];

/** Mirrors the backend's allowed status moves (cancelled/delivered are final). */
const NEXT_STATUS: Record<string, string[]> = {
  new: ['confirmed', 'cancelled'],
  confirmed: ['shipped', 'cancelled'],
  shipped: ['delivered'],
  delivered: [],
  cancelled: [],
};

interface OrdersData {
  orders: Order[];
}

export function Orders() {
  const [orders, setOrders] = useState<Order[]>([]);
  const [status, setStatus] = useState('');
  const [store, setStore] = useState('');
  const [loading, setLoading] = useState(true);
  const [error, setError] = useState('');

  const load = useCallback(async (s: string, st: string) => {
    setLoading(true);
    setError('');
    try {
      const data = await api<OrdersData>('GET', '/admin/orders', undefined, {
        status: s || undefined,
        store: st || undefined,
      });
      setOrders(data.orders ?? []);
    } catch (err) {
      setError(err instanceof ApiError ? err.message : 'Failed to load orders.');
    } finally {
      setLoading(false);
    }
  }, []);

  useEffect(() => {
    void load('', '');
  }, [load]);

  async function setOrderStatus(order: Order, next: string) {
    setError('');
    try {
      await api('PATCH', `/admin/orders/${order.id}/status`, { status: next });
      setOrders((prev) => prev.map((o) => (o.id === order.id ? { ...o, status: next } : o)));
    } catch (err) {
      setError(err instanceof ApiError ? err.message : 'Status change failed.');
      await load(status, store);
    }
  }

  return (
    <section>
      <div className="toolbar">
        <select value={status} onChange={(e) => { setStatus(e.target.value); void load(e.target.value, store); }}>
          <option value="">All statuses</option>
          {STATUSES.map((s) => (
            <option key={s} value={s}>
              {s}
            </option>
          ))}
        </select>
        <input placeholder="Store…" value={store} onChange={(e) => setStore(e.target.value)} onKeyDown={(e) => { if (e.key === 'Enter') void load(status, store); }} />
        <button onClick={() => void load(status, store)}>Filter</button>
      </div>

      {error && <p className="error">{error}</p>}

      {loading ? (
        <p className="muted">Loading…</p>
      ) : orders.length === 0 ? (
        <p className="muted">No orders.</p>
      ) : (
        <table>
          <thead>
            <tr>
              <th>Order</th>
              <th>Customer</th>
              <th>Items</th>
              <th>Total</th>
              <th>Payment</th>
              <th>Status</th>
            </tr>
          </thead>
          <tbody>
            {orders.map((o) => (
              <tr key={o.id}>
                <td>
                  {o.orderNumber}
                  {o.store ? <div className="muted">{o.store}</div> : null}
                </td>
                <td>{o.contact?.name ?? '—'}</td>
                <td>
                  {(o.items ?? []).length}
                  {(o.items ?? []).some((it) => it.size) && (
                    <div className="muted">{(o.items ?? []).map((it) => it.size).filter(Boolean).join(', ')}</div>
                  )}
                </td>
                <td>
                  {o.total} {o.currency}
                </td>
                <td>
                  {o.paymentMethod}
                  <div className="muted">{o.paymentStatus}</div>
                </td>
                <td>
                  <select value={o.status} onChange={(e) => void setOrderStatus(o, e.target.value)}>
                    {[o.status, ...(NEXT_STATUS[o.status] ?? [])].map((s) => (
                      <option key={s} value={s}>
                        {s}
                      </option>
                    ))}
                  </select>
                </td>
              </tr>
            ))}
          </tbody>
        </table>
      )}
    </section>
  );
}
