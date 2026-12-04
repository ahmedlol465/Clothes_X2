import { useEffect, useState } from 'react';
import { api, ApiError } from '../api';
import type { BuyLine } from '../types';

export function BuyList() {
  const [items, setItems] = useState<BuyLine[]>([]);
  const [loading, setLoading] = useState(true);
  const [error, setError] = useState('');

  useEffect(() => {
    (async () => {
      try {
        const data = await api<{ stores: BuyLine[] }>('GET', '/admin/orders/buy-list');
        setItems(data.stores ?? []);
      } catch (err) {
        setError(err instanceof ApiError ? err.message : 'Failed to load buy list.');
      } finally {
        setLoading(false);
      }
    })();
  }, []);

  if (loading) return <p className="muted">Loading…</p>;
  if (error) return <p className="error">{error}</p>;
  if (items.length === 0) return <p className="muted">Nothing to buy.</p>;

  return (
    <table>
      <thead>
        <tr>
          <th>Store</th>
          <th>Lines</th>
          <th>Store cost</th>
          <th>Customer total</th>
          <th>Margin</th>
        </tr>
      </thead>
      <tbody>
        {items.map((s) => (
          <tr key={s.store}>
            <td>{s.store}</td>
            <td>{s.lines.length}</td>
            <td>{s.storeCost}</td>
            <td>{s.customerTotal}</td>
            <td>{s.margin}</td>
          </tr>
        ))}
      </tbody>
    </table>
  );
}
