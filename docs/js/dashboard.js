import { listParts } from './db.js';
import { escapeHtml, initPage, showToast, t } from './shared.js';

await initPage('dashboard');
loadDashboard();

async function loadDashboard() {
  try {
    const parts = await listParts();
    const counts = { in_stock: 0, reserved: 0, checked_out: 0 };
    for (const part of parts) {
      if (Object.prototype.hasOwnProperty.call(counts, part.status)) counts[part.status] += 1;
    }
    document.querySelector('#count-total').textContent = String(parts.length);
    document.querySelector('#count-stock').textContent = String(counts.in_stock);
    document.querySelector('#count-reserved').textContent = String(counts.reserved);
    document.querySelector('#count-out').textContent = String(counts.checked_out);
    document.querySelector('#dashboard-empty').innerHTML = parts.length === 0
      ? `<div class="empty-state"><div class="empty-icon" aria-hidden="true">▤</div><h3>${escapeHtml(t('emptyTitle'))}</h3><p>${escapeHtml(t('emptyBody'))}</p><a class="primary-button" href="./part-form.html">＋ ${escapeHtml(t('addFirstPart'))}</a></div>`
      : `<div class="dashboard-link-card"><div><strong>${parts.length}</strong><p>${escapeHtml(t('inventory'))}</p></div><a class="secondary-button" href="./inventory.html">${escapeHtml(t('viewInventory'))} <span aria-hidden="true">←</span></a></div>`;
  } catch (error) {
    document.querySelector('#dashboard-empty').innerHTML =
      `<div class="empty-state"><h3>${escapeHtml(t('storageError'))}</h3><p>${escapeHtml(error.message)}</p><button id="dashboard-retry" class="secondary-button" type="button">${escapeHtml(t('retry'))}</button></div>`;
    document.querySelector('#dashboard-retry').addEventListener('click', loadDashboard);
    showToast(t('storageError'));
  }
}

window.addEventListener('focus', loadDashboard);
window.addEventListener('vertexstock-languagechange', loadDashboard);
