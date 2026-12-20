import { readBackup } from './db.js';
import { exportCsv, exportJson, importBackup } from './backup.js';
import { escapeHtml, initPage, showToast, t } from './shared.js';
import { isCloudConfigured } from './auth.js';
import { syncCloud } from './cloud.js';

await initPage('backups');
let selectedFile;

document.querySelector('#export-json').addEventListener('click', () => exportData('json'));
document.querySelector('#export-csv').addEventListener('click', () => exportData('csv'));
document.querySelector('#import-backup').addEventListener('change', selectBackup);
document.querySelector('#confirm-import').addEventListener('click', applyImport);
document.querySelector('#cancel-import').addEventListener('click', hideImportConfirmation);
document.querySelector('#sync-cloud')?.addEventListener('click', runCloudSync);
window.addEventListener('vertexstock-languagechange', updateConfirmation);

function updateConfirmation() {
  document.querySelector('#import-confirm-title').textContent = t('confirmImportTitle');
  document.querySelector('#import-confirm-copy').textContent = t('confirmImportBody');
  document.querySelector('#confirm-import').textContent = t('importConfirm');
  document.querySelector('#cancel-import').textContent = t('cancel');
}

async function exportData(format) {
  setMessage('');
  try {
    const backup = await readBackup();
    const exported = format === 'json' ? await exportJson(backup) : await exportCsv(backup);
    setMessage(t(exported ? 'backupReady' : 'backupCancelled'));
  } catch (error) {
    setMessage(`${t('backupError')} ${error.message}`, true);
  }
}

function selectBackup(event) {
  selectedFile = event.currentTarget.files?.[0];
  event.currentTarget.value = '';
  if (!selectedFile) return;
  document.querySelector('#confirm-import').disabled = false;
  updateConfirmation();
  document.querySelector('#import-confirmation').hidden = false;
}

async function applyImport() {
  if (!selectedFile) return;
  const file = selectedFile;
  selectedFile = undefined;
  const button = document.querySelector('#confirm-import');
  button.disabled = true;
  try {
    await importBackup(file);
    window.dispatchEvent(new CustomEvent('vertexstock-localdata-changed'));
    document.querySelector('#import-confirmation').hidden = true;
    setMessage(t('backupImported'));
  } catch (error) {
    setMessage(`${t('importError')} ${error.message}`, true);
  } finally {
    button.disabled = false;
  }
}

function hideImportConfirmation() {
  selectedFile = undefined;
  document.querySelector('#import-confirmation').hidden = true;
}

function setMessage(message, isError = false) {
  const target = document.querySelector('#backup-message');
  target.textContent = message;
  target.classList.toggle('form-error', isError);
  target.classList.toggle('success-message', !isError && Boolean(message));
  if (message) showToast(message);
}

async function runCloudSync() {
  if (!isCloudConfigured()) {
    setMessage('Configure Supabase in docs/js/supabase-config.js first.', true);
    return;
  }
  const button = document.querySelector('#sync-cloud');
  button.disabled = true;
  try {
    await syncCloud();
    setMessage(t('syncComplete'));
  } catch (error) {
    setMessage(error.message === 'CLOUD_TABLES_MISSING'
      ? t('cloudSetupRequired')
      : `${t('syncFailed')} ${error.message}`, true);
  } finally {
    button.disabled = false;
  }
}
