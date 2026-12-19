import { replaceAllData } from './db.js';

const PART_FIELDS = [
  'id', 'name', 'category', 'car_brand', 'car_model', 'year_range', 'oem_code',
  'vin_notes', 'storage_zone', 'condition', 'status', 'photos', 'created_at', 'updated_at',
];
const MOVEMENT_FIELDS = [
  'id', 'part_id', 'action', 'timestamp', 'previous_status', 'new_status',
  'previous_location', 'new_location', 'technician_name', 'note',
];
const STATUSES = new Set(['in_stock', 'reserved', 'checked_out']);
const CONDITIONS = new Set(['original_used', 'refurbished', 'tested']);
const ACTIONS = new Set(['check_in', 'reserve', 'check_out', 'location_transfer']);

export async function exportJson(backup) {
  return downloadFile(
    `vertexstock-backup-${dateStamp()}.json`,
    JSON.stringify(backup, null, 2),
    'application/json',
  );
}

export async function exportCsv(backup) {
  const headers = ['record_type', ...PART_FIELDS, ...MOVEMENT_FIELDS.filter((field) => !PART_FIELDS.includes(field))];
  const rows = [headers];
  for (const part of backup.parts) {
    rows.push(headers.map((field) => field === 'record_type' ? 'part'
      : field === 'photos' ? JSON.stringify(part.photos ?? [])
        : part[field] ?? ''));
  }
  for (const movement of backup.movements) {
    rows.push(headers.map((field) => field === 'record_type' ? 'movement' : movement[field] ?? ''));
  }
  const csv = `\uFEFF${rows.map((row) => row.map(escapeCsv).join(',')).join('\r\n')}`;
  return downloadFile(`vertexstock-backup-${dateStamp()}.csv`, csv, 'text/csv;charset=utf-8');
}

export async function importBackup(file) {
  const contents = await file.text();
  const extension = file.name.toLowerCase().split('.').pop();
  let parts;
  let movements;
  if (extension === 'json' || file.type.includes('json')) {
    const data = JSON.parse(contents);
    if (data?.format !== 'vertexstock-auto-backup' || data?.version !== 1) {
      throw new Error('Unsupported or invalid backup format.');
    }
    parts = data.parts;
    movements = data.movements;
  } else if (extension === 'csv' || file.type.includes('csv')) {
    ({ parts, movements } = decodeCsv(contents));
  } else {
    throw new Error('Choose a VertexStock JSON or CSV backup file.');
  }
  const validated = validateRecords(parts, movements);
  await replaceAllData(validated.parts, validated.movements);
}

function validateRecords(parts, movements) {
  if (!Array.isArray(parts) || !Array.isArray(movements)) throw new Error('Backup records are missing.');
  const partIds = new Set();
  const normalizedParts = parts.map((part) => {
    if (!part || typeof part !== 'object') throw new Error('Invalid part record.');
    const record = Object.fromEntries(PART_FIELDS.map((field) => [field, part[field]]));
    for (const field of ['id', 'name', 'storage_zone', 'created_at', 'updated_at']) {
      if (typeof record[field] !== 'string' || record[field].trim() === '') {
        throw new Error(`Part is missing ${field}.`);
      }
    }
    if (partIds.has(record.id)) throw new Error('Backup contains duplicate part IDs.');
    partIds.add(record.id);
    if (!STATUSES.has(record.status) || !CONDITIONS.has(record.condition)) throw new Error('Part has an unknown status or condition.');
    if (!Array.isArray(record.photos) || record.photos.length > 4 ||
        record.photos.some((photo) => typeof photo !== 'string' ||
          !/^data:image\/(?:jpeg|png|webp);base64,/i.test(photo) || photo.length > 2500000)) {
      throw new Error('Part photo data is invalid.');
    }
    for (const field of PART_FIELDS) {
      if (field !== 'photos' && typeof record[field] !== 'string') record[field] = '';
    }
    return record;
  });
  const movementIds = new Set();
  const normalizedMovements = movements.map((movement) => {
    if (!movement || typeof movement !== 'object') throw new Error('Invalid movement record.');
    const record = Object.fromEntries(MOVEMENT_FIELDS.map((field) => [field, movement[field]]));
    for (const field of ['id', 'part_id', 'action', 'timestamp', 'new_status', 'technician_name']) {
      if (typeof record[field] !== 'string' || record[field].trim() === '') {
        throw new Error(`Movement is missing ${field}.`);
      }
    }
    if (movementIds.has(record.id)) throw new Error('Backup contains duplicate movement IDs.');
    movementIds.add(record.id);
    if (!partIds.has(record.part_id) || !ACTIONS.has(record.action) || !STATUSES.has(record.new_status)) {
      throw new Error('Movement references an unknown part or action.');
    }
    if (record.previous_status !== null && record.previous_status !== '' && !STATUSES.has(record.previous_status)) {
      throw new Error('Movement has an unknown previous status.');
    }
    for (const field of MOVEMENT_FIELDS) {
      if (field !== 'previous_status' && typeof record[field] !== 'string') record[field] = '';
    }
    return record;
  });
  return { parts: normalizedParts, movements: normalizedMovements };
}

function decodeCsv(contents) {
  const [headers, ...rows] = parseCsv(contents.replace(/^\uFEFF/, ''));
  const allFields = ['record_type', ...PART_FIELDS, ...MOVEMENT_FIELDS.filter((field) => !PART_FIELDS.includes(field))];
  if (!headers || headers[0] !== 'record_type' || !allFields.every((field) => headers.includes(field))) {
    throw new Error('CSV backup header is incomplete.');
  }
  const parts = [];
  const movements = [];
  for (const row of rows) {
    if (row.every((value) => value === '')) continue;
    const record = Object.fromEntries(headers.map((field, index) => [field, row[index] ?? '']));
    const type = record.record_type;
    delete record.record_type;
    if (type === 'part') {
      try {
        record.photos = JSON.parse(record.photos || '[]');
      } catch {
        throw new Error('CSV contains invalid photo data.');
      }
      parts.push(record);
    } else if (type === 'movement') {
      record.previous_status ||= null;
      movements.push(record);
    } else {
      throw new Error('CSV contains an unknown record type.');
    }
  }
  return { parts, movements };
}

function parseCsv(input) {
  const rows = [];
  let row = [];
  let value = '';
  let quoted = false;
  for (let index = 0; index < input.length; index += 1) {
    const char = input[index];
    if (quoted) {
      if (char === '"' && input[index + 1] === '"') {
        value += '"';
        index += 1;
      } else if (char === '"') {
        quoted = false;
      } else {
        value += char;
      }
    } else if (char === '"' && value.length === 0) {
      quoted = true;
    } else if (char === ',') {
      row.push(value);
      value = '';
    } else if (char === '\n' || char === '\r') {
      row.push(value);
      value = '';
      rows.push(row);
      row = [];
      if (char === '\r' && input[index + 1] === '\n') index += 1;
    } else {
      value += char;
    }
  }
  if (quoted) throw new Error('CSV has an unclosed quoted field.');
  if (value.length || row.length) {
    row.push(value);
    rows.push(row);
  }
  return rows;
}

function escapeCsv(value) {
  const text = value === null || value === undefined ? '' : String(value);
  return /[",\r\n]/.test(text) ? `"${text.replaceAll('"', '""')}"` : text;
}

async function downloadFile(filename, contents, type) {
  const blob = new Blob([contents], { type });
  if ('share' in navigator && 'canShare' in navigator && 'File' in window) {
    const file = new File([blob], filename, { type });
    if (navigator.canShare({ files: [file] })) {
      try {
        await navigator.share({ files: [file], title: filename });
        return true;
      } catch (error) {
        if (error.name === 'AbortError') return false;
        if (error.name !== 'NotAllowedError') throw error;
      }
    }
  }
  const url = URL.createObjectURL(blob);
  const anchor = document.createElement('a');
  anchor.href = url;
  anchor.download = filename;
  anchor.click();
  setTimeout(() => URL.revokeObjectURL(url), 1000);
  return true;
}

function dateStamp() {
  return new Date().toISOString().slice(0, 10);
}
