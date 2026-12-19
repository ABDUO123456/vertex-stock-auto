import { SUPABASE_CONFIG } from './supabase-config.js';
import { getSession, isCloudConfigured } from './auth.js';
import { readBackup, replaceAllData } from './db.js';

function restUrl(path) {
  return `${SUPABASE_CONFIG.url.replace(/\/$/, '')}/rest/v1${path}`;
}

function headers(session) {
  return {
    apikey: SUPABASE_CONFIG.anonKey,
    Authorization: `Bearer ${session.access_token}`,
    'Content-Type': 'application/json',
  };
}

async function cloudRequest(path, options = {}) {
  const session = getSession();
  if (!isCloudConfigured() || !session?.access_token) throw new Error('CLOUD_NOT_CONFIGURED');
  const response = await fetch(restUrl(path), {
    ...options,
    headers: { ...headers(session), ...(options.headers ?? {}) },
  });
  if (!response.ok) {
    const body = await response.json().catch(() => ({}));
    throw new Error(body.message || body.details || `Cloud sync failed (${response.status}).`);
  }
  if (response.status === 204) return null;
  return response.json();
}

export async function syncCloud() {
  const session = getSession();
  if (!session?.user?.id) throw new Error('CLOUD_NOT_CONFIGURED');
  const shopId = session.user.id;
  const local = await readBackup();

  await cloudRequest('/sync_shop', {
    method: 'POST',
    headers: { Prefer: 'resolution=merge-duplicates' },
    body: JSON.stringify({
      shop_id: shopId,
      shop_name: session.user.user_metadata?.shop_name || session.user.email,
      parts: local.parts.map((part) => ({ id: part.id, data: part })),
      movements: local.movements.map((movement) => ({ id: movement.id, data: movement })),
    }),
  }).catch(async (error) => {
    // The SQL RPC is the preferred path; this fallback supports direct table setup.
    if (!String(error.message).includes('(404)')) throw error;
    await upsertTableFallback('parts', local.parts, shopId);
    await upsertTableFallback('movements', local.movements, shopId);
  });

  const remoteParts = await cloudRequest(`/parts?shop_id=eq.${encodeURIComponent(shopId)}&select=id,data`);
  const remoteMovements = await cloudRequest(`/movements?shop_id=eq.${encodeURIComponent(shopId)}&select=id,data`);
  await replaceAllData(
    remoteParts.map((row) => row.data),
    remoteMovements.map((row) => row.data),
  );
}

async function upsertTableFallback(table, records, shopId) {
  if (!records.length) return;
  await cloudRequest(`/${table}`, {
    method: 'POST',
    headers: { Prefer: 'resolution=merge-duplicates,return=minimal' },
    body: JSON.stringify(records.map((record) => ({
      id: record.id,
      shop_id: shopId,
      data: record,
    }))),
  });
}
