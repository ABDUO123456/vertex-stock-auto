import { initPage, showToast, t } from './shared.js';
import { isCloudConfigured, signIn, signUp, validateSession } from './auth.js';

initPage('login');

const form = document.querySelector('#auth-form');
const loginTab = document.querySelector('#login-tab');
const signupTab = document.querySelector('#signup-tab');
const shopField = document.querySelector('#shop-name-field');
const submit = document.querySelector('#auth-submit');
const error = document.querySelector('#auth-error');
let mode = 'login';

if (await validateSession()) {
  location.replace('./index.html');
}

if (!isCloudConfigured()) {
  document.querySelector('#cloud-status').textContent =
    'Configure Supabase in docs/js/supabase-config.js before using accounts.';
  submit.disabled = true;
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

form.addEventListener('submit', async (event) => {
  event.preventDefault();
  error.textContent = '';
  submit.disabled = true;
  submit.textContent = t('loading');
  try {
    const shopName = document.querySelector('#shop-name').value.trim();
    const email = document.querySelector('#email').value.trim();
    const password = document.querySelector('#password').value;
    if (!email || !password || (mode === 'signup' && !shopName)) {
      throw new Error(t('required'));
    }
    if (mode === 'signup') {
      await signUp({ shopName, email, password });
    } else {
      await signIn({ email, password });
    }
    showToast(t(mode === 'signup' ? 'accountCreated' : 'signedIn'));
    location.replace('./index.html');
  } catch (caught) {
    error.textContent = caught.message === 'CLOUD_NOT_CONFIGURED'
      ? 'Cloud account setup is not configured.'
      : caught.message;
  } finally {
    submit.disabled = false;
    if (mode === 'login') submit.textContent = t('signIn');
    else submit.textContent = t('createAccount');
  }
});
