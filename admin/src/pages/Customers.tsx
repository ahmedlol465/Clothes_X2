import { useEffect, useState } from 'react';
import { api, ApiError } from '../api';
import type { Customer } from '../types';

export function Customers() {
  const [customers, setCustomers] = useState<Customer[]>([]);
  const [loading, setLoading] = useState(true);
  const [error, setError] = useState('');

  useEffect(() => {
    (async () => {
      try {
        const data = await api<{ customers: Customer[] }>('GET', '/admin/customers');
        setCustomers(data.customers ?? []);
      } catch (err) {
        setError(err instanceof ApiError ? err.message : 'Failed to load customers.');
      } finally {
        setLoading(false);
      }
    })();
  }, []);

  if (loading) return <p className="muted">Loading…</p>;
  if (error) return <p className="error">{error}</p>;
  if (customers.length === 0) return <p className="muted">No customers yet.</p>;

  return (
    <table>
      <thead>
        <tr>
          <th>Name</th>
          <th>Phone</th>
          <th>City</th>
          <th>Orders</th>
          <th>Spent</th>
          <th>Last order</th>
        </tr>
      </thead>
      <tbody>
        {customers.map((c, i) => (
          <tr key={c.phone ?? i}>
            <td>{c.name}</td>
            <td>{c.phone ?? '—'}</td>
            <td>{c.city ?? '—'}</td>
            <td>{c.orders}</td>
            <td>
              {c.spent} {c.currency ?? ''}
            </td>
            <td>
              {c.lastOrderNumber ?? '—'}
              {c.lastStatus ? <div className="muted">{c.lastStatus}</div> : null}
            </td>
          </tr>
        ))}
      </tbody>
    </table>
  );
}
