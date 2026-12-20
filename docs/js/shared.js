import { translate } from './i18n.js';
import { getShopName, isCloudConfigured, signOut, validateSession } from './auth.js';
import { claimUnassignedLocalData } from './db.js';
import { syncCloud } from './cloud.js';

const languageKey = 'vertexstock-language';
const storedLanguage = localStorage.getItem(languageKey);
let language = ['ar', 'fr', 'en'].includes(storedLanguage) ? storedLanguage : 'ar';
let cloudSyncTimer;
let cloudSyncPromise;
let cloudSyncPending = false;

export function t(key) {
  return translate(language, key);
}

export function escapeHtml(value) {
  return String(value ?? '').replace(/[&<>"']/g, (character) => ({
    '&': '&amp;',
    '<': '&lt;',
    '>': '&gt;',
    '"': '&quot;',
    "'": '&#39;',
  })[character]);
}

export function formatDate(value) {
  if (!value) return '—';
  const date = new Date(value);
  if (Number.isNaN(date.getTime())) return String(value);
  return new Intl.DateTimeFormat(language, {
    year: 'numeric',
    month: 'short',
    day: 'numeric',
    hour: '2-digit',
    minute: '2-digit',
  }).format(date);
}

export function newId(prefix = 'record') {
  return globalThis.crypto?.randomUUID?.()
    ?? `${prefix}-${Date.now()}-${Math.random().toString(36).slice(2, 12)}`;
}

export function showToast(message) {
  const toast = document.querySelector('#toast');
  if (!toast) return;
  toast.textContent = message;
  toast.classList.add('visible');
  clearTimeout(showToast.timer);
  showToast.timer = setTimeout(() => toast.classList.remove('visible'), 2800);
}

async function syncAccountData() {
  if (cloudSyncPromise) {
    cloudSyncPending = true;
    return cloudSyncPromise;
  }
  cloudSyncPromise = (async () => {
    do {
      cloudSyncPending = false;
      try {
        await syncCloud();
      } catch (error) {
        const message = error.message === 'CLOUD_TABLES_MISSING'
          ? t('cloudSetupRequired')
          : `${t('cloudSyncUnavailable')} ${error.message}`;
        showToast(message);
      }
    } while (cloudSyncPending);
  })();
  try {
    await cloudSyncPromise;
  } finally {
    cloudSyncPromise = undefined;
  }
}

export function applyLanguage() {
  document.documentElement.lang = language;
  document.documentElement.dir = language === 'ar' ? 'rtl' : 'ltr';
  document.querySelectorAll('[data-i18n]').forEach((element) => {
    element.textContent = t(element.dataset.i18n);
  });
  document.querySelectorAll('[data-i18n-placeholder]').forEach((element) => {
    element.placeholder = t(element.dataset.i18nPlaceholder);
  });
  document.querySelectorAll('[data-i18n-aria-label]').forEach((element) => {
    element.setAttribute('aria-label', t(element.dataset.i18nAriaLabel));
  });
  document.querySelectorAll('[data-i18n-title]').forEach((element) => {
    element.title = t(element.dataset.i18nTitle);
  });
  const selector = document.querySelector('#language');
  if (selector) selector.value = language;
  window.dispatchEvent(new CustomEvent('vertexstock-languagechange', {
    detail: { language },
  }));
}

function renderShell(activePage) {
  const header = document.querySelector('#site-header');
  const nav = document.querySelector('#site-nav');
  if (header) {
    header.innerHTML = `
      <a class="brand" href="./index.html" aria-label="VertexStock Auto">
        <span class="brand-mark" aria-hidden="true">V</span>
        <span><strong data-i18n="appName">VertexStock Auto</strong><small data-i18n="yardInventory">YARD INVENTORY</small></span>
      </a>
      <div class="header-actions">
        <label class="sr-only" for="language" data-i18n="language">Language</label>
        <select id="language" class="language-select" data-i18n-aria-label="language">
          <option value="ar">العربية</option><option value="fr">Français</option><option value="en">English</option>
        </select>
        <a class="icon-button" href="./backups.html" data-i18n-aria-label="backups" data-i18n-title="backups">
          <svg viewBox="0 0 24 24" aria-hidden="true"><path d="M12 3v12m0 0 4-4m-4 4-4-4M5 17v3h14v-3"/></svg>
        </a>
        <button id="account-button" class="account-button" type="button" hidden>
          <span id="account-shop"></span>
          <span aria-hidden="true">⌄</span>
        </button>
      </div>`;
  }
  if (nav) {
    const active = activePage === 'backups' ? 'backups' : activePage === 'inventory' ? 'inventory' : 'overview';
    nav.innerHTML = `
      <a class="nav-item ${active === 'overview' ? 'active' : ''}" href="./index.html"><span aria-hidden="true">▦</span><span data-i18n="overview">Overview</span></a>
      <a class="nav-item ${active === 'inventory' ? 'active' : ''}" href="./inventory.html"><span aria-hidden="true">▤</span><span data-i18n="inventory">Inventory</span></a>
      <a class="nav-item ${active === 'backups' ? 'active' : ''}" href="./backups.html"><span aria-hidden="true">↥</span><span data-i18n="backups">Backups</span></a>`;
  }
}

export async function initPage(activePage) {
  renderShell(activePage);
  applyLanguage();
  if (activePage !== 'login' && isCloudConfigured()) {
    const session = await validateSession();
    if (!session) {
      location.replace('./login.html');
      return;
    }
    await claimUnassignedLocalData();
    window.addEventListener('vertexstock-localdata-changed', () => {
      clearTimeout(cloudSyncTimer);
      cloudSyncTimer = setTimeout(syncAccountData, 350);
    });
    window.addEventListener('focus', syncAccountData);
    window.addEventListener('online', syncAccountData);
    await syncAccountData();
    const accountButton = document.querySelector('#account-button');
    const accountShop = document.querySelector('#account-shop');
    if (accountButton && accountShop) {
      accountShop.textContent = getShopName(session);
      accountButton.hidden = false;
      accountButton.addEventListener('click', async () => {
        if (!window.confirm(t('confirmSignOut'))) return;
        await signOut();
        location.replace('./login.html');
      });
    }
  }
  document.querySelector('#language')?.addEventListener('change', (event) => {
    language = ['ar', 'fr', 'en'].includes(event.target.value) ? event.target.value : 'ar';
    localStorage.setItem(languageKey, language);
    applyLanguage();
  });
  if ('serviceWorker' in navigator && location.protocol !== 'file:') {
    navigator.serviceWorker.register('./sw.js', { scope: './' })
      .catch((error) => console.error('VertexStock offline cache registration failed:', error));
  }
  if (navigator.storage?.persist) {
    navigator.storage.persist().catch((error) => {
      console.warn('Persistent local storage could not be requested:', error);
    });
  }
}
