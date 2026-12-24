import { listParts } from './db.js';
import { escapeHtml, initPage, showToast, t } from './shared.js';

await initPage('inventory');
const list = document.querySelector('#parts-list');
let parts = [];
let inventoryError = '';

document.querySelector('#search-input').addEventListener('input', render);
document.querySelector('#status-filter').addEventListener('change', render);
document.querySelector('#condition-filter').addEventListener('change', render);
document.querySelector('#add-part-button').addEventListener('click', () => {
  location.href = './part-form.html';
});
window.addEventListener('focus', loadParts);
window.addEventListener('vertexstock-languagechange', render);

loadParts();

async function loadParts() {
  try {
    parts = await listParts();
    inventoryError = '';
    render();
  } catch (error) {
    inventoryError = error.message || 'Local inventory database is unavailable.';
    render();
  }
}

function render() {
  if (!list) return;
  if (inventoryError) {
    list.innerHTML = `<div class="empty-state"><h3>${escapeHtml(t('storageError'))}</h3><p>${escapeHtml(inventoryError)}</p><button class="secondary-button" type="button" id="retry-inventory-inline">${escapeHtml(t('retry'))}</button></div>`;
    document.querySelector('#retry-inventory-inline').addEventListener('click', loadParts);
    return;
  }
  const query = document.querySelector('#search-input').value.trim().toLocaleLowerCase();
  const status = document.querySelector('#status-filter').value;
  const condition = document.querySelector('#condition-filter').value;
  const filtered = parts.filter((part) => {
    if (status && part.status !== status) return false;
    if (condition && part.condition !== condition) return false;
    const fields = [part.name, part.category, part.car_brand, part.car_model,
      part.year_range, part.oem_code, part.vin_notes, part.storage_zone];
    return !query || fields.join(' ').toLocaleLowerCase().includes(query);
  });
  if (!filtered.length) {
    list.innerHTML = parts.length
      ? `<div class="empty-state"><div class="empty-icon" aria-hidden="true">⌕</div><h3>${escapeHtml(t('noResults'))}</h3></div>`
      : `<div class="empty-state"><div class="empty-icon" aria-hidden="true">▤</div><h3>${escapeHtml(t('emptyTitle'))}</h3><p>${escapeHtml(t('emptyBody'))}</p><a class="primary-button" href="./part-form.html">＋ ${escapeHtml(t('addFirstPart'))}</a></div>`;
    return;
  }
  list.innerHTML = filtered.map(renderPartCard).join('');
  list.querySelectorAll('[data-open-part]').forEach((element) => {
    element.addEventListener('click', () => {
      location.href = `./part.html?id=${encodeURIComponent(element.dataset.openPart)}`;
    });
    element.addEventListener('keydown', (event) => {
      if (event.key === 'Enter' || event.key === ' ') {
        event.preventDefault();
        location.href = `./part.html?id=${encodeURIComponent(element.dataset.openPart)}`;
      }
    });
  });
  list.querySelectorAll('[data-movement]').forEach((button) => {
    button.addEventListener('click', () => {
      location.href = `./movement.html?id=${encodeURIComponent(button.dataset.partId)}&action=${button.dataset.movement}`;
    });
  });
}

function renderPartCard(part) {
  const photo = part.photos?.[0];
  const statusLabel = statusTranslation(part.status);
  const partName = part.name || t('partUnnamed');
  const action = part.status === 'checked_out' || part.status === 'reserved'
    ? 'check_in' : 'check_out';
  const actionLabel = action === 'check_in' ? t('checkInAction') : t('checkOutAction');
  const image = photo
    ? `<img src="${escapeHtml(photo)}" alt="" loading="lazy">`
    : '<span aria-hidden="true">⚙</span>';
  return `<article class="part-card">
    <div class="part-card-main" data-open-part="${escapeHtml(part.id)}" tabindex="0" role="link" aria-label="${escapeHtml(partName)}">
      <div class="part-thumb">${image}</div>
      <div class="part-card-text"><h3>${escapeHtml(partName)}</h3>
        <p class="part-card-sub">${escapeHtml([part.car_brand, part.car_model, part.oem_code].filter(Boolean).join(' · ') || part.category || t('noPhoto'))}</p>
        <p class="part-zone">${escapeHtml(part.storage_zone || t('locationNotSet'))}</p>
      </div>
    </div>
    <div class="part-card-bottom"><span class="status-pill status-${escapeHtml(part.status)}">${escapeHtml(statusLabel)}</span>
      <button class="quick-button" type="button" data-movement="${action}" data-part-id="${escapeHtml(part.id)}">${escapeHtml(actionLabel)}</button>
    </div>
  </article>`;
}

function statusTranslation(status) {
  return t(({ in_stock: 'inStock', reserved: 'reservedStatus', checked_out: 'checkedOutStatus' })[status] ?? 'inStock');
}
