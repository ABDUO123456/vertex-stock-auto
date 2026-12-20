import { SUPABASE_CONFIG } from './supabase-config.js';

const SESSION_KEY = 'vertexstock-supabase-session';

export function isCloudConfigured() {
  return Boolean(SUPABASE_CONFIG.url && SUPABASE_CONFIG.anonKey);
}

function authUrl(path) {
  return `${SUPABASE_CONFIG.url.replace(/\/$/, '')}/auth/v1${path}`;
}

function headers(session) {
  const result = {
    apikey: SUPABASE_CONFIG.anonKey,
    'Content-Type': 'application/json',
  };
  if (session?.access_token) result.Authorization = `Bearer ${session.access_token}`;
  return result;
}

async function request(path, options = {}, session) {
  let response;
  try {
    response = await fetch(authUrl(path), {
      ...options,
      headers: { ...headers(session), ...(options.headers ?? {}) },
    });
  } catch (error) {
    if (error instanceof TypeError) throw new Error('AUTH_NETWORK_ERROR');
    throw error;
  }
  const body = await response.json().catch(() => ({}));
  if (!response.ok) {
    const code = body.error_code || body.code || '';
    const message = body.msg || body.error_description || body.message || '';
    if (response.status === 401) throw new Error('AUTH_UNAUTHORIZED');
    if (response.status === 429) {
      const retryAfter = Number(
        response.headers.get('Retry-After') || body.retry_after || body.retryAfter,
      );
      const error = new Error('RATE_LIMITED');
      if (Number.isFinite(retryAfter) && retryAfter > 0) {
        error.retryAfterSeconds = Math.ceil(retryAfter);
      }
      throw error;
    }
    if (code === 'email_not_confirmed') {
      throw new Error('EMAIL_NOT_CONFIRMED');
    }
    if (code === 'weak_password') {
      throw new Error('WEAK_PASSWORD');
    }
    if (code === 'email_exists') {
      throw new Error('EMAIL_EXISTS');
    }
    if (code === 'invalid_credentials' || (response.status === 400 && path.startsWith('/token?'))) {
      throw new Error('INVALID_CREDENTIALS');
    }
    if (response.status === 400) throw new Error('AUTH_REQUEST_FAILED');
    throw new Error(message || 'Authentication failed.');
  }
  return body;
}

export function getSession() {
  try {
    return JSON.parse(localStorage.getItem(SESSION_KEY) || 'null');
  } catch {
    return null;
  }
}

export function saveSession(session) {
  localStorage.setItem(SESSION_KEY, JSON.stringify(session));
}

export function clearSession() {
  localStorage.removeItem(SESSION_KEY);
}

export async function signUp({ shopName, email, password }) {
  if (!isCloudConfigured()) throw new Error('CLOUD_NOT_CONFIGURED');
  const session = await request('/signup', {
    method: 'POST',
    body: JSON.stringify({
      email: email.trim(),
      password,
      data: { shop_name: shopName.trim() },
    }),
  });
  if (session.access_token) saveSession(session);
  return session;
}

export async function getAuthSettings() {
  if (!isCloudConfigured()) throw new Error('CLOUD_NOT_CONFIGURED');
  return request('/settings', { method: 'GET' });
}

export async function signIn({ email, password }) {
  if (!isCloudConfigured()) throw new Error('CLOUD_NOT_CONFIGURED');
  const session = await request('/token?grant_type=password', {
    method: 'POST',
    body: JSON.stringify({ email: email.trim(), password }),
  });
  saveSession(session);
  return session;
}

export async function validateSession() {
  const session = getSession();
  if (!session?.access_token) return null;
  try {
    await request('/user', { method: 'GET' }, session);
    return session;
  } catch (error) {
    if (error.message === 'AUTH_NETWORK_ERROR') return session;
    if (error.message === 'AUTH_UNAUTHORIZED' && session.refresh_token) {
      try {
        const refreshed = await request('/token?grant_type=refresh_token', {
          method: 'POST',
          body: JSON.stringify({ refresh_token: session.refresh_token }),
        });
        saveSession(refreshed);
        return refreshed;
      } catch (refreshError) {
        if (refreshError.message === 'AUTH_NETWORK_ERROR') return session;
      }
    }
    clearSession();
    return null;
  }
}

export async function signOut() {
  const session = getSession();
  clearSession();
  if (session?.access_token && isCloudConfigured()) {
    await request('/logout', { method: 'POST' }, session).catch(() => {});
  }
}

export function getShopName(session = getSession()) {
  return session?.user?.user_metadata?.shop_name
    || session?.user?.email
    || '';
}
