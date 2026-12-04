import type { SessionUser } from './types';

export const API_BASE: string =
  (import.meta.env.VITE_API_BASE_URL as string | undefined)?.replace(/\/$/, '') ??
  'http://localhost:3002/api';

const TOKEN_KEY = 'x2_admin_token';
let token: string | null = localStorage.getItem(TOKEN_KEY);

export function getToken(): string | null {
  return token;
}

export function setToken(next: string | null): void {
  token = next;
  if (next) localStorage.setItem(TOKEN_KEY, next);
  else localStorage.removeItem(TOKEN_KEY);
}

export class ApiError extends Error {
  status: number;
  constructor(status: number, message: string) {
    super(message);
    this.status = status;
  }
}

interface Envelope {
  success?: boolean;
  data?: unknown;
  message?: string | string[];
  error?: string;
}

export async function api<T>(
  method: string,
  path: string,
  body?: unknown,
  query?: Record<string, string | undefined>,
): Promise<T> {
  const url = new URL(API_BASE + path);
  if (query) {
    for (const [key, value] of Object.entries(query)) {
      if (value) url.searchParams.set(key, value);
    }
  }
  const res = await fetch(url, {
    method,
    headers: {
      'Content-Type': 'application/json',
      ...(token ? { Authorization: `Bearer ${token}` } : {}),
    },
    body: body === undefined ? undefined : JSON.stringify(body),
  });
  let payload: Envelope = {};
  try {
    payload = (await res.json()) as Envelope;
  } catch {
    /* non-JSON error body */
  }
  if (!res.ok || payload.success === false) {
    const raw = payload.message ?? payload.error ?? `Request failed (HTTP ${res.status})`;
    throw new ApiError(res.status, Array.isArray(raw) ? raw.join(', ') : String(raw));
  }
  return payload.data as T;
}

export async function login(email: string, password: string): Promise<void> {
  const data = await api<{ accessToken: string }>('POST', '/auth/login', { email, password });
  setToken(data.accessToken);
}

export async function logout(): Promise<void> {
  try {
    await api('POST', '/auth/logout');
  } catch {
    /* token may already be invalid */
  }
  setToken(null);
}

export function me(): Promise<SessionUser> {
  return api<SessionUser>('GET', '/auth/me');
}
