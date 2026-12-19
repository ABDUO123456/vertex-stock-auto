import { getPart, recordMovement } from './db.js';
import { escapeHtml, initPage, showToast, t } from './shared.js';

await initPage('inventory');
const params = new URLSearchParams(location.search);
const partId = params.get('id');
const action = params.get('action');
const labels = {
  reserve: 'reserveAction',
  check_out: 'checkOutAction',
  check_in: 'checkInAction',
  location_transfer: 'transferAction',
};
const error = document.querySelector('#movement-form-error');
document.querySelector('#movement-form').addEventListener('submit', submitMovement);
document.querySelector('#cancel-movement').addEventListener('click', () => {
  location.href = partId ? `./part.html?id=${encodeURIComponent(partId)}` : './inventory.html';
});
window.addEventListener('vertexstock-languagechange', updateText);
loadPart();

function updateText() {
  const labelKey = labels[action];
  document.querySelector('#movement-page-title').textContent = t(labelKey ?? 'stockMovement');
  document.querySelector('#movement-action-label').textContent = t(labelKey ?? 'stockMovement');
  document.querySelector('#movement-location-field').classList.toggle('hidden', action !== 'location_transfer');
  document.querySelector('#movement-location').required = action === 'location_transfer';
}

async function loadPart() {
  updateText();
  if (!partId || !labels[action]) {
    error.textContent = t('noResults');
    document.querySelector('#submit-movement').disabled = true;
    return;
  }
  try {
    const part = await getPart(partId);
    if (!part) {
      error.textContent = t('noResults');
      document.querySelector('#submit-movement').disabled = true;
      return;
    }
    document.querySelector('#movement-part-summary').innerHTML =
      `<strong>${escapeHtml(part.name)}</strong><span>${escapeHtml(part.storage_zone)} · ${escapeHtml(statusTranslation(part.status))}</span>`;
  } catch (problem) {
    error.textContent = problem.message;
    document.querySelector('#submit-movement').disabled = true;
  }
}

async function submitMovement(event) {
  event.preventDefault();
  error.textContent = '';
  const form = event.currentTarget;
  if (!form.reportValidity()) return;
  const button = document.querySelector('#submit-movement');
  button.disabled = true;
  try {
    await recordMovement({
      partId,
      action,
      technicianName: document.querySelector('#movement-technician').value.trim(),
      note: document.querySelector('#movement-note').value,
      newLocation: document.querySelector('#movement-location').value,
    });
    showToast(t('movementSaved'));
    location.assign(`./part.html?id=${encodeURIComponent(partId)}`);
  } catch (problem) {
    if (problem.message === 'TECHNICIAN_REQUIRED') error.textContent = t('technicianRequired');
    else if (problem.message === 'LOCATION_REQUIRED') error.textContent = t('locationRequired');
    else error.textContent = problem.message;
    button.disabled = false;
  }
}

function statusTranslation(status) {
  return t(({ in_stock: 'inStock', reserved: 'reservedStatus', checked_out: 'checkedOutStatus' })[status] ?? 'inStock');
}
