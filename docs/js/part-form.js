import { getPart, saveNewPart, updatePart } from './db.js';
import { escapeHtml, initPage, newId, showToast, t } from './shared.js';

await initPage('inventory');
const form = document.querySelector('#part-form');
const id = new URLSearchParams(location.search).get('id');
let currentPart = null;
let photos = [];

if (id) document.querySelector('#save-part').disabled = true;
form.addEventListener('submit', save);
document.querySelector('#photo-gallery').addEventListener('change', addPhoto);
document.querySelector('#photo-camera').addEventListener('change', addPhoto);
document.querySelector('#photo-preview').addEventListener('click', (event) => {
  const button = event.target.closest('[data-remove-photo]');
  if (!button) return;
  photos.splice(Number(button.dataset.removePhoto), 1);
  renderPhotos();
});
window.addEventListener('vertexstock-languagechange', () => {
  updateFormTitle();
  renderPhotos();
});

if (id) loadPart();
else renderPhotos();

async function loadPart() {
  try {
    currentPart = await getPart(id);
    if (!currentPart) {
      showToast(t('noResults'));
      location.replace('./inventory.html');
      return;
    }
    for (const [field, value] of Object.entries({
      'part-name': currentPart.name,
      'part-category': currentPart.category,
      'part-zone': currentPart.storage_zone,
      'part-brand': currentPart.car_brand,
      'part-model': currentPart.car_model,
      'part-years': currentPart.year_range,
      'part-oem': currentPart.oem_code,
      'part-condition': currentPart.condition,
      'part-vin': currentPart.vin_notes,
    })) {
      document.getElementById(field).value = value ?? '';
    }
    photos = [...(currentPart.photos ?? [])];
    updateFormTitle();
    document.querySelector('#save-part').disabled = false;
    renderPhotos();
  } catch (error) {
    showFormError(error.message);
  }
}

async function addPhoto(event) {
  const input = event.currentTarget;
  const file = input.files?.[0];
  input.value = '';
  if (!file) return;
  if (photos.length >= 4) {
    showFormError(t('photoLimit'));
    return;
  }
  if (file.size > 25 * 1024 * 1024) {
    showFormError(t('photoError'));
    return;
  }
  try {
    photos.push(await compressPhoto(file));
    showFormError('');
    renderPhotos();
  } catch (error) {
    showFormError(`${t('photoError')} ${error.message}`);
  }
}

async function compressPhoto(file) {
  let source;
  if ('createImageBitmap' in window) {
    source = await createImageBitmap(file);
  } else {
    source = await loadImage(file);
  }
  const width = source.width || source.naturalWidth;
  const height = source.height || source.naturalHeight;
  if (!width || !height) throw new Error('Image dimensions could not be read.');
  const scale = Math.min(1, 1440 / Math.max(width, height));
  const canvas = document.createElement('canvas');
  canvas.width = Math.max(1, Math.round(width * scale));
  canvas.height = Math.max(1, Math.round(height * scale));
  const context = canvas.getContext('2d', { alpha: false });
  if (!context) throw new Error('Image processing is unavailable.');
  context.fillStyle = '#fff';
  context.fillRect(0, 0, canvas.width, canvas.height);
  context.drawImage(source, 0, 0, canvas.width, canvas.height);
  source.close?.();
  const blob = await new Promise((resolve, reject) => {
    canvas.toBlob((result) => result ? resolve(result) : reject(new Error('Compression failed.')), 'image/jpeg', 0.76);
  });
  return new Promise((resolve, reject) => {
    const reader = new FileReader();
    reader.onload = () => resolve(reader.result);
    reader.onerror = () => reject(reader.error ?? new Error('Could not read compressed image.'));
    reader.readAsDataURL(blob);
  });
}

function loadImage(file) {
  return new Promise((resolve, reject) => {
    const url = URL.createObjectURL(file);
    const image = new Image();
    image.onload = () => {
      URL.revokeObjectURL(url);
      resolve(image);
    };
    image.onerror = () => {
      URL.revokeObjectURL(url);
      reject(new Error('Could not decode this image.'));
    };
    image.src = url;
  });
}

function renderPhotos() {
  const preview = document.querySelector('#photo-preview');
  if (!preview) return;
  preview.innerHTML = photos.map((photo, index) => `<div class="photo-tile"><img src="${escapeHtml(photo)}" alt="${escapeHtml(t('partPhotos'))}"><button class="photo-remove" type="button" data-remove-photo="${index}" aria-label="${escapeHtml(t('removePhoto'))}">×</button></div>`).join('');
  document.querySelector('#photo-count').textContent = `${photos.length} / 4`;
  document.querySelector('#photo-gallery').disabled = photos.length >= 4;
  document.querySelector('#photo-camera').disabled = photos.length >= 4;
}

function updateFormTitle() {
  document.querySelector('#part-form-title').textContent = t(currentPart ? 'editPart' : 'newPart');
}

async function save(event) {
  event.preventDefault();
  showFormError('');
  if (!form.reportValidity()) return;
  const technician = document.querySelector('#part-technician').value.trim();
  if (!technician) {
    showFormError(t('technicianRequired'));
    return;
  }
  const now = new Date().toISOString();
  const part = {
    id: currentPart?.id ?? newId('part'),
    name: document.querySelector('#part-name').value.trim(),
    category: document.querySelector('#part-category').value.trim(),
    car_brand: document.querySelector('#part-brand').value.trim(),
    car_model: document.querySelector('#part-model').value.trim(),
    year_range: document.querySelector('#part-years').value.trim(),
    oem_code: document.querySelector('#part-oem').value.trim(),
    vin_notes: document.querySelector('#part-vin').value.trim(),
    storage_zone: document.querySelector('#part-zone').value.trim(),
    condition: document.querySelector('#part-condition').value,
    status: currentPart?.status ?? 'in_stock',
    photos: [...photos],
    created_at: currentPart?.created_at ?? now,
    updated_at: now,
  };
  const button = document.querySelector('#save-part');
  button.disabled = true;
  try {
    if (currentPart) await updatePart(part, technician, document.querySelector('#part-note').value);
    else await saveNewPart(part, technician, document.querySelector('#part-note').value);
    showToast(t('partSaved'));
    location.assign(`./part.html?id=${encodeURIComponent(part.id)}`);
  } catch (error) {
    showFormError(error.message === 'TECHNICIAN_REQUIRED' ? t('technicianRequired') : error.message);
    button.disabled = false;
  }
}

function showFormError(message) {
  document.querySelector('#part-form-error').textContent = message;
}
