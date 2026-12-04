import { useCallback, useEffect, useState } from 'react';
import type { FormEvent } from 'react';
import { api, ApiError } from '../api';
import type { Product, ProductList } from '../types';

interface FormState {
  id: string | null;
  name: string;
  price: string;
  originalPrice: string;
  category: string;
  store: string;
  imageUrl: string;
  color: string;
  sizes: string;
  inStock: boolean;
  reason: string;
}

const emptyForm: FormState = {
  id: null,
  name: '',
  price: '',
  originalPrice: '',
  category: '',
  store: '',
  imageUrl: '',
  color: '',
  sizes: '',
  inStock: true,
  reason: '',
};

function toForm(p: Product): FormState {
  return {
    id: p.id,
    name: p.name ?? '',
    price: String(p.price ?? ''),
    originalPrice: p.originalPrice != null ? String(p.originalPrice) : '',
    category: p.category ?? '',
    store: p.store ?? '',
    imageUrl: p.imageUrl ?? '',
    color: p.color ?? '',
    sizes: (p.sizes ?? []).join(', '),
    inStock: p.inStock !== false,
    reason: p.reason ?? '',
  };
}

function toBody(f: FormState): Record<string, unknown> {
  const body: Record<string, unknown> = {
    name: f.name.trim(),
    price: Number(f.price),
    inStock: f.inStock,
  };
  if (f.originalPrice.trim()) body.originalPrice = Number(f.originalPrice);
  if (f.category.trim()) body.category = f.category.trim();
  if (f.store.trim()) body.store = f.store.trim();
  if (f.imageUrl.trim()) body.imageUrl = f.imageUrl.trim();
  if (f.color.trim()) body.color = f.color.trim();
  if (f.reason.trim()) body.reason = f.reason.trim();
  const sizes = f.sizes
    .split(',')
    .map((s) => s.trim())
    .filter(Boolean);
  if (sizes.length) body.sizes = sizes;
  return body;
}

const PAGE = 50;

export function Products() {
  const [items, setItems] = useState<Product[]>([]);
  const [total, setTotal] = useState(0);
  const [offset, setOffset] = useState(0);
  const [q, setQ] = useState('');
  const [loading, setLoading] = useState(true);
  const [error, setError] = useState('');
  const [form, setForm] = useState<FormState | null>(null);
  const [notice, setNotice] = useState('');

  const load = useCallback(async (query: string, off: number) => {
    setLoading(true);
    setError('');
    try {
      const data = await api<ProductList>('GET', '/admin/products', undefined, {
        q: query || undefined,
        limit: String(PAGE),
        offset: String(off),
      });
      setItems(data.products ?? []);
      setTotal(data.total ?? 0);
      setOffset(data.offset ?? off);
    } catch (err) {
      setError(err instanceof ApiError ? err.message : 'Failed to load products.');
    } finally {
      setLoading(false);
    }
  }, []);

  useEffect(() => {
    void load('', 0);
  }, [load]);

  async function save(e: FormEvent) {
    e.preventDefault();
    if (!form) return;
    setError('');
    setNotice('');
    try {
      if (form.id) {
        await api('PATCH', `/admin/products/${form.id}`, toBody(form));
      } else {
        await api('POST', '/admin/products', toBody(form));
      }
      setForm(null);
      setNotice('Product saved.');
      await load(q, offset);
    } catch (err) {
      setError(err instanceof ApiError ? err.message : 'Save failed.');
    }
  }

  async function remove(p: Product) {
    if (!window.confirm(`Delete "${p.name}"?`)) return;
    setError('');
    try {
      await api('DELETE', `/admin/products/${p.id}`);
      await load(q, offset);
    } catch (err) {
      setError(err instanceof ApiError ? err.message : 'Delete failed.');
    }
  }

  return (
    <section>
      <div className="toolbar">
        <input
          placeholder="Search products…"
          value={q}
          onChange={(e) => setQ(e.target.value)}
          onKeyDown={(e) => {
            if (e.key === 'Enter') void load(q, 0);
          }}
        />
        <button onClick={() => void load(q, 0)}>Search</button>
        <button className="primary" onClick={() => setForm(emptyForm)}>
          + Add product
        </button>
        <span className="muted">{total} products</span>
      </div>

      {notice && <p className="ok">{notice}</p>}
      {error && <p className="error">{error}</p>}

      {form && (
        <form className="panel" onSubmit={save}>
          <h3>{form.id ? 'Edit product' : 'Add product'}</h3>
          <div className="grid">
            <label>
              Name *
              <input required value={form.name} onChange={(e) => setForm({ ...form, name: e.target.value })} />
            </label>
            <label>
              Price (EGP) *
              <input required type="number" min="0" step="0.01" value={form.price} onChange={(e) => setForm({ ...form, price: e.target.value })} />
            </label>
            <label>
              Original price
              <input type="number" min="0" step="0.01" value={form.originalPrice} onChange={(e) => setForm({ ...form, originalPrice: e.target.value })} />
            </label>
            <label>
              Category
              <input value={form.category} onChange={(e) => setForm({ ...form, category: e.target.value })} />
            </label>
            <label>
              Store
              <input value={form.store} onChange={(e) => setForm({ ...form, store: e.target.value })} />
            </label>
            <label>
              Image URL
              <input value={form.imageUrl} onChange={(e) => setForm({ ...form, imageUrl: e.target.value })} />
            </label>
            <label>
              Color
              <input value={form.color} onChange={(e) => setForm({ ...form, color: e.target.value })} />
            </label>
            <label>
              Sizes (comma separated)
              <input placeholder="S, M, L" value={form.sizes} onChange={(e) => setForm({ ...form, sizes: e.target.value })} />
            </label>
            <label>
              Reason / notes
              <input value={form.reason} onChange={(e) => setForm({ ...form, reason: e.target.value })} />
            </label>
            <label className="check">
              <input type="checkbox" checked={form.inStock} onChange={(e) => setForm({ ...form, inStock: e.target.checked })} />
              In stock
            </label>
          </div>
          <div className="row">
            <button type="submit" className="primary">
              Save
            </button>
            <button type="button" onClick={() => setForm(null)}>
              Cancel
            </button>
          </div>
        </form>
      )}

      {loading ? (
        <p className="muted">Loading…</p>
      ) : items.length === 0 ? (
        <p className="muted">No products.</p>
      ) : (
        <table>
          <thead>
            <tr>
              <th>Name</th>
              <th>Store</th>
              <th>Category</th>
              <th>Price</th>
              <th>Sizes</th>
              <th>Stock</th>
              <th></th>
            </tr>
          </thead>
          <tbody>
            {items.map((p) => (
              <tr key={p.id}>
                <td>{p.name}</td>
                <td>{p.store ?? '—'}</td>
                <td>{p.category ?? '—'}</td>
                <td>{p.price}</td>
                <td>{(p.sizes ?? []).join(', ') || '—'}</td>
                <td>{p.inStock === false ? 'Out' : 'In'}</td>
                <td className="row">
                  <button onClick={() => setForm(toForm(p))}>Edit</button>
                  <button className="danger" onClick={() => void remove(p)}>
                    Delete
                  </button>
                </td>
              </tr>
            ))}
          </tbody>
        </table>
      )}

      <div className="row">
        <button disabled={offset === 0} onClick={() => void load(q, Math.max(0, offset - PAGE))}>
          ← Prev
        </button>
        <span className="muted">
          {offset + 1}–{Math.min(offset + PAGE, total)} of {total}
        </span>
        <button disabled={offset + PAGE >= total} onClick={() => void load(q, offset + PAGE)}>
          Next →
        </button>
      </div>
    </section>
  );
}
