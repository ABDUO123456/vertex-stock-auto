import { getMovements, getPart } from './db.js';
import { escapeHtml, formatDate, initPage, showToast, t } from './shared.js';

await initPage('inventory');
const partId = new URLSearchParams(location.search).get('id');
const content = document.querySelector('#part-content');
let loadedPart;
let loadedMovements = [];
window.addEventListener('vertexstock-languagechange', () => {
  if (loadedPart) render(loadedPart, loadedMovements);
});
loadPart();

async function loadPart() {
  if (!partId) {
    showError(t('noResults'));
    return;
  }
  try {
    const [part, movements] = await Promise.all([getPart(partId), getMovements(partId)]);
    if (!part) {
      showError(t('noResults'));
      return;
    }
    loadedPart = part;
    loadedMovements = movements;
    render(part, movements);
  } catch (error) {
    showError(error.message);
  }
}

function render(part, movements) {
  const actionButtons = [
    ...(part.status === 'in_stock' ? [['reserve', 'reserveAction', 'secondary-button']] : []),
    ...(part.status === 'in_stock' || part.status === 'reserved'
      ? [['check_out', 'checkOutAction', 'primary-button']] : []),
    ...(part.status === 'checked_out' || part.status === 'reserved'
      ? [['check_in', 'checkInAction', 'primary-button']] : []),
    ['location_transfer', 'transferAction', 'secondary-button'],
  ];
  const details = [
    ['category', part.category],
    ['carBrand', part.car_brand],
    ['carModel', part.car_model],
    ['yearRange', part.year_range],
    ['oemCode', part.oem_code],
    ['vinNotes', part.vin_notes],
    ['storageZone', part.storage_zone],
    ['condition', conditionTranslation(part.condition)],
    ['created', formatDate(part.created_at)],
    ['updated', formatDate(part.updated_at)],
  ].filter(([, value]) => value);
  content.innerHTML = `
    <div class="page-heading"><a class="back-link" href="./inventory.html">← ${escapeHtml(t('inventory'))}</a><p class="eyebrow">${escapeHtml(t('partRecord'))}</p><h1>${escapeHtml(part.name || t('partUnnamed'))}</h1><p class="subheading">${escapeHtml([part.car_brand, part.car_model, part.oem_code].filter(Boolean).join(' · '))}</p></div>
    ${part.photos?.length ? `<div class="detail-photos">${part.photos.map((photo) => `<img class="detail-photo" src="${escapeHtml(photo)}" alt="${escapeHtml(part.name)}">`).join('')}</div>` : ''}
    <div class="detail-hero"><span class="status-pill status-${escapeHtml(part.status)}">${escapeHtml(statusTranslation(part.status))}</span><a class="secondary-button" href="./part-form.html?id=${encodeURIComponent(part.id)}">${escapeHtml(t('editPart'))}</a></div>
    <div class="details-grid">${details.map(([key, value]) => `<div class="detail-cell"><span>${escapeHtml(t(key))}</span><strong>${escapeHtml(value)}</strong></div>`).join('')}</div>
    <section class="page-section"><p class="eyebrow">${escapeHtml(t('actions'))}</p><div class="detail-actions">${actionButtons.map(([action, label, style]) => `<a class="${style}" href="./movement.html?id=${encodeURIComponent(part.id)}&action=${action}">${escapeHtml(t(label))}</a>`).join('')}</div></section>
    <section class="page-section"><h2 class="timeline-heading">${escapeHtml(t('movementHistory'))}</h2><div class="timeline">${movements.length ? movements.map(renderMovement).join('') : `<p class="muted">${escapeHtml(t('noMovements'))}</p>`}</div></section>`;
}

function renderMovement(movement) {
  const actionKey = ({
    check_in: 'actionCheckIn',
    reserve: 'actionReservation',
    check_out: 'actionCheckOut',
    location_transfer: 'actionLocationTransfer',
  })[movement.action] ?? 'stockMovement';
  const status = movement.previous_status && movement.previous_status !== movement.new_status
    ? `${statusTranslation(movement.previous_status)} → ${statusTranslation(movement.new_status)}`
    : '';
  const location = movement.previous_location !== movement.new_location
    ? `${movement.previous_location ? `${t('from')} ${movement.previous_location}` : ''} → ${t('to')} ${movement.new_location}`
    : '';
  const meta = [status, location, `${t('technicianBy')}: ${movement.technician_name || t('notSpecified')}`].filter(Boolean).join(' · ');
  return `<article class="movement-item"><div class="movement-head"><strong>${escapeHtml(t(actionKey))}</strong><time>${escapeHtml(formatDate(movement.timestamp))}</time></div><p class="movement-meta">${escapeHtml(meta)}</p>${movement.note ? `<p class="movement-note">${escapeHtml(movement.note)}</p>` : ''}</article>`;
}

function statusTranslation(status) {
  return t(({ in_stock: 'inStock', reserved: 'reservedStatus', checked_out: 'checkedOutStatus' })[status] ?? 'inStock');
}

function conditionTranslation(condition) {
  return t(({ original_used: 'originalUsed', refurbished: 'refurbished', tested: 'tested' })[condition] ?? 'originalUsed');
}

function showError(message) {
  content.innerHTML = `<div class="empty-state"><h2>${escapeHtml(message)}</h2><a class="secondary-button" href="./inventory.html">${escapeHtml(t('inventory'))}</a></div>`;
}
