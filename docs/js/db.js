import { getSession, isCloudConfigured } from './auth.js';

const DATABASE_NAME = 'vertexstock-auto';
const DATABASE_VERSION = 1;
let databasePromise;

function activeAccountId() {
  return getSession()?.user?.id || '';
}

function requireAccount() {
  const accountId = activeAccountId();
  if (isCloudConfigured() && !accountId) throw new Error('AUTH_REQUIRED');
  return accountId;
}

function accountRecord(record) {
  const accountId = activeAccountId();
  return accountId ? { ...record, account_id: accountId } : record;
}

function belongsToAccount(record, accountId = activeAccountId()) {
  return accountId ? record.account_id === accountId : !record.account_id;
}

function notifyLocalDataChanged() {
  if (activeAccountId() && typeof window !== 'undefined') {
    window.dispatchEvent(new CustomEvent('vertexstock-localdata-changed'));
  }
}

export async function claimUnassignedLocalData() {
  const accountId = activeAccountId();
  if (!accountId) return;
  const db = await openDatabase();
  const transaction = db.transaction(['parts', 'movements'], 'readwrite');
  const done = transactionDone(transaction);
  const partsStore = transaction.objectStore('parts');
  const movementsStore = transaction.objectStore('movements');
  const [parts, movements] = await Promise.all([
    requestResult(partsStore.getAll()),
    requestResult(movementsStore.getAll()),
  ]);
  for (const part of parts) {
    if (!part.account_id) partsStore.put({ ...part, account_id: accountId });
  }
  for (const movement of movements) {
    if (!movement.account_id) movementsStore.put({ ...movement, account_id: accountId });
  }
  await done;
}

export function openDatabase() {
  if (databasePromise) return databasePromise;
  databasePromise = new Promise((resolve, reject) => {
    const request = indexedDB.open(DATABASE_NAME, DATABASE_VERSION);
    request.onupgradeneeded = () => {
      const database = request.result;
      if (!database.objectStoreNames.contains('parts')) {
        const parts = database.createObjectStore('parts', { keyPath: 'id' });
        parts.createIndex('status', 'status');
        parts.createIndex('updated_at', 'updated_at');
      }
      if (!database.objectStoreNames.contains('movements')) {
        const movements = database.createObjectStore('movements', { keyPath: 'id' });
        movements.createIndex('part_id', 'part_id');
        movements.createIndex('timestamp', 'timestamp');
      }
    };
    request.onsuccess = () => {
      const database = request.result;
      database.onversionchange = () => {
        database.close();
        databasePromise = undefined;
      };
      resolve(database);
    };
    request.onerror = () => {
      databasePromise = undefined;
      reject(request.error ?? new Error('Unable to open local inventory database.'));
    };
    request.onblocked = () => {
      databasePromise = undefined;
      reject(new Error('Close other VertexStock tabs to upgrade local storage.'));
    };
  });
  return databasePromise;
}

function requestResult(request) {
  return new Promise((resolve, reject) => {
    request.onsuccess = () => resolve(request.result);
    request.onerror = () => reject(request.error ?? new Error('Local database request failed.'));
  });
}

function transactionDone(transaction) {
  return new Promise((resolve, reject) => {
    transaction.oncomplete = () => resolve();
    transaction.onerror = () => reject(transaction.error ?? new Error('Database transaction failed.'));
    transaction.onabort = () => reject(transaction.error ?? new Error('Database transaction was cancelled.'));
  });
}

function newId() {
  return globalThis.crypto?.randomUUID?.()
    ?? `movement-${Date.now()}-${Math.random().toString(36).slice(2, 12)}`;
}

export async function listParts() {
  const accountId = requireAccount();
  const db = await openDatabase();
  const transaction = db.transaction('parts', 'readonly');
  const result = await requestResult(transaction.objectStore('parts').getAll());
  return result
    .filter((part) => belongsToAccount(part, accountId))
    .sort((a, b) => b.updated_at.localeCompare(a.updated_at));
}

export async function getPart(id) {
  const accountId = requireAccount();
  const db = await openDatabase();
  const part = await requestResult(db.transaction('parts', 'readonly').objectStore('parts').get(id));
  return part && belongsToAccount(part, accountId) ? part : undefined;
}

export async function getMovements(partId) {
  const accountId = requireAccount();
  const db = await openDatabase();
  const transaction = db.transaction('movements', 'readonly');
  const records = await requestResult(transaction.objectStore('movements').index('part_id').getAll(partId));
  return records
    .filter((movement) => belongsToAccount(movement, accountId))
    .sort((a, b) => b.timestamp.localeCompare(a.timestamp));
}

export async function saveNewPart(part, technicianName, note = '') {
  requireAccount();
  if (!technicianName.trim()) throw new Error('TECHNICIAN_REQUIRED');
  if (part.status !== 'in_stock') throw new Error('New parts must start in stock.');
  const now = new Date().toISOString();
  const movement = {
    id: newId(),
    part_id: part.id,
    action: 'check_in',
    timestamp: now,
    previous_status: null,
    new_status: part.status,
    previous_location: '',
    new_location: part.storage_zone,
    technician_name: technicianName.trim(),
    note: note.trim(),
  };
  await writeRecords([['parts', 'put', accountRecord({ ...part, created_at: now, updated_at: now })],
    ['movements', 'put', accountRecord(movement)]]);
}

export async function updatePart(part, technicianName, note = '') {
  requireAccount();
  const db = await openDatabase();
  const transaction = db.transaction(['parts', 'movements'], 'readwrite');
  const done = transactionDone(transaction);
  const parts = transaction.objectStore('parts');
  const current = await requestResult(parts.get(part.id));
  if (!current || !belongsToAccount(current)) {
    transaction.abort();
    await done.catch(() => {});
    throw new Error('This part no longer exists.');
  }
  const updated = {
    ...part,
    status: current.status,
    created_at: current.created_at,
    updated_at: new Date().toISOString(),
  };
  parts.put(accountRecord(updated));
  if (current.storage_zone !== updated.storage_zone) {
    if (!technicianName.trim()) {
      transaction.abort();
      await done.catch(() => {});
      throw new Error('TECHNICIAN_REQUIRED');
    }
    transaction.objectStore('movements').put(accountRecord({
      id: newId(),
      part_id: current.id,
      action: 'location_transfer',
      timestamp: updated.updated_at,
      previous_status: current.status,
      new_status: current.status,
      previous_location: current.storage_zone,
      new_location: updated.storage_zone,
      technician_name: technicianName.trim(),
      note: note.trim(),
    }));
  }
  await done;
  notifyLocalDataChanged();
}

export async function recordMovement({ partId, action, technicianName, note, newLocation }) {
  requireAccount();
  if (!technicianName.trim()) throw new Error('TECHNICIAN_REQUIRED');
  const db = await openDatabase();
  const transaction = db.transaction(['parts', 'movements'], 'readwrite');
  const done = transactionDone(transaction);
  const parts = transaction.objectStore('parts');
  const part = await requestResult(parts.get(partId));
  if (!part || !belongsToAccount(part)) {
    transaction.abort();
    await done.catch(() => {});
    throw new Error('This part no longer exists.');
  }
  let newStatus = part.status;
  let location = part.storage_zone;
  if (action === 'reserve') {
    if (part.status !== 'in_stock') throw new Error('Only in-stock parts can be reserved.');
    newStatus = 'reserved';
  } else if (action === 'check_out') {
    if (part.status !== 'in_stock' && part.status !== 'reserved') {
      throw new Error('Only available or reserved parts can be checked out.');
    }
    newStatus = 'checked_out';
  } else if (action === 'check_in') {
    if (part.status !== 'checked_out' && part.status !== 'reserved') {
      throw new Error('Only checked-out or reserved parts can be returned.');
    }
    newStatus = 'in_stock';
  } else if (action === 'location_transfer') {
    location = newLocation?.trim() ?? '';
    if (!location) throw new Error('LOCATION_REQUIRED');
    if (location === part.storage_zone) throw new Error('Choose a different storage zone.');
  } else {
    throw new Error(`Unsupported stock movement: ${action}`);
  }

  const now = new Date().toISOString();
  parts.put(accountRecord({ ...part, status: newStatus, storage_zone: location, updated_at: now }));
  transaction.objectStore('movements').put(accountRecord({
    id: newId(),
    part_id: part.id,
    action,
    timestamp: now,
    previous_status: part.status,
    new_status: newStatus,
    previous_location: part.storage_zone,
    new_location: location,
    technician_name: technicianName.trim(),
    note: note.trim(),
  }));
  await done;
  notifyLocalDataChanged();
}

export async function readBackup() {
  const accountId = requireAccount();
  const db = await openDatabase();
  const transaction = db.transaction(['parts', 'movements'], 'readonly');
  const [parts, movements] = await Promise.all([
    requestResult(transaction.objectStore('parts').getAll()),
    requestResult(transaction.objectStore('movements').getAll()),
  ]);
  const filteredParts = parts.filter((part) => belongsToAccount(part, accountId));
  const filteredMovements = movements.filter((movement) => belongsToAccount(movement, accountId));
  return {
    format: 'vertexstock-auto-backup',
    version: 1,
    exported_at: new Date().toISOString(),
    parts: filteredParts,
    movements: filteredMovements,
  };
}

export async function replaceAllData(parts, movements) {
  const accountId = requireAccount();
  const db = await openDatabase();
  const transaction = db.transaction(['parts', 'movements'], 'readwrite');
  const done = transactionDone(transaction);
  const partStore = transaction.objectStore('parts');
  const movementStore = transaction.objectStore('movements');
  if (accountId) {
    const [existingParts, existingMovements] = await Promise.all([
      requestResult(partStore.getAll()),
      requestResult(movementStore.getAll()),
    ]);
    for (const part of existingParts) {
      if (part.account_id === accountId) partStore.delete(part.id);
    }
    for (const movement of existingMovements) {
      if (movement.account_id === accountId) movementStore.delete(movement.id);
    }
  } else {
    partStore.clear();
    movementStore.clear();
  }
  for (const part of parts) partStore.put(accountRecord(part));
  for (const movement of movements) movementStore.put(accountRecord(movement));
  await done;
}

async function writeRecords(records) {
  const db = await openDatabase();
  const transaction = db.transaction(['parts', 'movements'], 'readwrite');
  const done = transactionDone(transaction);
  for (const [store, action, value] of records) transaction.objectStore(store)[action](value);
  await done;
  notifyLocalDataChanged();
}
