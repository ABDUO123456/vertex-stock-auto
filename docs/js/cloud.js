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
    if (response.status === 404) throw new Error('CLOUD_TABLES_MISSING');
    throw new Error(body.message || body.details || `Cloud sync failed (${response.status}).`);
  }
  if (response.status === 204) return null;
  const body = await response.text();
  return body ? JSON.parse(body) : null;
}

export async function syncCloud() {
  const session = getSession();
  if (!session?.user?.id) throw new Error('CLOUD_NOT_CONFIGURED');
  const shopId = session.user.id;
  const local = await readBackup();

  const remoteParts = await cloudRequest(`/parts?shop_id=eq.${encodeURIComponent(shopId)}&select=id,data`);
  const remoteMovements = await cloudRequest(`/movements?shop_id=eq.${encodeURIComponent(shopId)}&select=id,data`);
  const parts = mergeRecords(
    local.parts,
    remoteParts.map((row) => row.data),
    (part) => Date.parse(part.updated_at) || 0,
  );
  const movements = mergeRecords(
    local.movements,
    remoteMovements.map((row) => row.data),
    (movement) => Date.parse(movement.timestamp) || 0,
  );
  await upsertTableFallback('parts', parts, shopId);
  await upsertTableFallback('movements', movements, shopId);
  await replaceAllData(parts, movements);
}

function mergeRecords(localRecords, remoteRecords, timestamp) {
  const merged = new Map(remoteRecords.map((record) => [record.id, record]));
  for (const local of localRecords) {
    const remote = merged.get(local.id);
    if (!remote || timestamp(local) >= timestamp(remote)) merged.set(local.id, local);
  }
  return [...merged.values()];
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
