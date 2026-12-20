import { initPage, showToast, t } from './shared.js';
import { getAuthSettings, isCloudConfigured, signIn, signUp, validateSession } from './auth.js';
import { claimUnassignedLocalData } from './db.js';

await initPage('login');

const form = document.querySelector('#auth-form');
const loginTab = document.querySelector('#login-tab');
const signupTab = document.querySelector('#signup-tab');
const shopField = document.querySelector('#shop-name-field');
const submit = document.querySelector('#auth-submit');
const error = document.querySelector('#auth-error');
let mode = 'login';

if (await validateSession()) {
  await claimUnassignedLocalData();
  location.replace('./index.html');
}

if (!isCloudConfigured()) {
  document.querySelector('#cloud-status').textContent =
    'Configure Supabase in docs/js/supabase-config.js before using accounts.';
  submit.disabled = true;
} else {
  updateConfirmationStatus();
  window.addEventListener('vertexstock-languagechange', updateConfirmationStatus);
}

loginTab.addEventListener('click', () => setMode('login'));
signupTab.addEventListener('click', () => setMode('signup'));

function setMode(nextMode) {
  mode = nextMode;
  loginTab.classList.toggle('active', mode === 'login');
  signupTab.classList.toggle('active', mode === 'signup');
  shopField.hidden = mode !== 'signup';
  document.querySelector('#password').autocomplete =
    mode === 'login' ? 'current-password' : 'new-password';
  submit.textContent = t(mode === 'login' ? 'signIn' : 'createAccount');
  error.textContent = '';
}

async function updateConfirmationStatus() {
  const status = document.querySelector('#cloud-status');
  try {
    const settings = await getAuthSettings();
    status.textContent = settings.mailer_autoconfirm === false
      ? t('emailConfirmationEnabled')
      : t('emailConfirmationDisabled');
    status.classList.toggle('auth-status-warning', settings.mailer_autoconfirm === false);
  } catch {
    status.textContent = t('authSettingsUnavailable');
  }
}

form.addEventListener('submit', async (event) => {
  event.preventDefault();
  error.textContent = '';
  submit.disabled = true;
  submit.textContent = t('loading');
  try {
    const shopName = document.querySelector('#shop-name').value.trim();
    const emailInput = document.querySelector('#email');
    const email = emailInput.value.trim();
    const password = document.querySelector('#password').value;
    if (!email || !password || (mode === 'signup' && !shopName)) {
      throw new Error(t('required'));
    }
    if (!emailInput.validity.valid) {
      throw new Error(t('invalidEmail'));
    }
    if (mode === 'signup' && password.length < 6) {
      throw new Error(t('passwordTooShort'));
    }
    if (mode === 'signup') {
      const session = await signUp({ shopName, email, password });
      if (!session.access_token) {
        error.textContent = t('accountCreatedNeedsConfirmation');
        submit.disabled = false;
        submit.textContent = t('createAccount');
        return;
      }
    } else {
      await signIn({ email, password });
    }
    await claimUnassignedLocalData();
    showToast(t(mode === 'signup' ? 'accountCreated' : 'signedIn'));
    location.replace('./index.html');
  } catch (caught) {
    if (caught.message === 'CLOUD_NOT_CONFIGURED') {
      error.textContent = 'Cloud account setup is not configured.';
    } else if (caught.message === 'AUTH_NETWORK_ERROR') {
      error.textContent = t('authNetworkError');
    } else if (caught.message === 'RATE_LIMITED') {
      error.textContent = caught.retryAfterSeconds
        ? t('authRateLimitedWithSeconds').replace('{seconds}', String(caught.retryAfterSeconds))
        : t('authRateLimited');
    } else if (caught.message === 'EMAIL_NOT_CONFIRMED') {
      error.textContent = t('authEmailNotConfirmed');
    } else if (caught.message === 'WEAK_PASSWORD') {
      error.textContent = t('passwordTooShort');
    } else if (caught.message === 'EMAIL_EXISTS') {
      error.textContent = t('authEmailExists');
    } else if (caught.message === 'INVALID_CREDENTIALS') {
      error.textContent = t('authInvalidCredentials');
    } else if (caught.message === 'AUTH_REQUEST_FAILED') {
      error.textContent = t('authRequestFailed');
    } else {
      error.textContent = caught.message;
    }
  } finally {
    submit.disabled = false;
    if (mode === 'login') submit.textContent = t('signIn');
    else submit.textContent = t('createAccount');
  }
});
