import { useEffect, useState } from 'react';
import { api, getToken, logout, me } from './api';
import type { OrderStats, SessionUser } from './types';
import { Login } from './pages/Login';
import { Products } from './pages/Products';
import { Orders } from './pages/Orders';
import { Customers } from './pages/Customers';
import { BuyList } from './pages/BuyList';

type Tab = 'products' | 'orders' | 'customers' | 'buylist';

export default function App() {
  const [user, setUser] = useState<SessionUser | null>(null);
  const [checking, setChecking] = useState(true);
  const [authError, setAuthError] = useState('');
  const [tab, setTab] = useState<Tab>('products');
  const [stats, setStats] = useState<OrderStats | null>(null);

  useEffect(() => {
    (async () => {
      if (!getToken()) {
        setChecking(false);
        return;
      }
      try {
        const u = await me();
        if (u.role === 'admin') setUser(u);
        else setAuthError('This account is not an admin.');
      } catch {
        /* expired session: show login */
      } finally {
        setChecking(false);
      }
    })();
  }, []);

  useEffect(() => {
    if (!user) return;
    api<OrderStats>('GET', '/admin/orders/stats')
      .then(setStats)
      .catch(() => setStats(null));
  }, [user]);

  if (checking) return <p className="muted center">Loading…</p>;

  if (!user) {
    return (
      <>
        {authError && <p className="error center">{authError}</p>}
        <Login onReady={() => me().then((u) => setUser(u))} />
      </>
    );
  }

  return (
    <div className="layout">
      <header>
        <h1>Clothes_X2 Admin</h1>
        <nav>
          {(
            [
              ['products', 'Products'],
              ['orders', 'Orders'],
              ['customers', 'Customers'],
              ['buylist', 'Buy list'],
            ] as [Tab, string][]
          ).map(([key, label]) => (
            <button key={key} className={tab === key ? 'active' : ''} onClick={() => setTab(key)}>
              {label}
            </button>
          ))}
        </nav>
        <div className="who">
          <span className="muted">{user.name ?? user.email ?? 'admin'}</span>
          <button
            onClick={() => {
              void logout();
              setUser(null);
            }}
          >
            Sign out
          </button>
        </div>
      </header>

      {stats && (
        <div className="stats">
          <div className="stat">
            <div className="stat-num">{stats.orders}</div>
            <div className="muted">Orders</div>
          </div>
          <div className="stat">
            <div className="stat-num">{stats.byStatus?.new ?? 0}</div>
            <div className="muted">New</div>
          </div>
          <div className="stat">
            <div className="stat-num">{stats.revenue}</div>
            <div className="muted">Revenue</div>
          </div>
        </div>
      )}

      <main>
        {tab === 'products' && <Products />}
        {tab === 'orders' && <Orders />}
        {tab === 'customers' && <Customers />}
        {tab === 'buylist' && <BuyList />}
      </main>
    </div>
  );
}
