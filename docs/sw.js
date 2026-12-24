const CACHE_NAME = 'vertexstock-auto-v13';
const APP_SHELL = [
  './',
  './index.html',
  './inventory.html',
  './part.html',
  './part-form.html',
  './movement.html',
  './backups.html',
  './login.html',
  './styles.css',
  './manifest.json',
  './assets/icon.svg',
  './assets/apple-touch-icon.svg',
  './js/backup.js',
  './js/auth.js',
  './js/cloud.js',
  './js/backups-page.js',
  './js/dashboard.js',
  './js/db.js',
  './js/i18n.js',
  './js/inventory.js',
  './js/movement-page.js',
  './js/part-detail.js',
  './js/part-form.js',
  './js/shared.js',
  './js/supabase-config.js',
  './js/login.js',
];

self.addEventListener('install', (event) => {
  event.waitUntil(
    caches.open(CACHE_NAME)
      .then((cache) => cache.addAll(APP_SHELL))
      .then(() => self.skipWaiting()),
  );
});

self.addEventListener('activate', (event) => {
  event.waitUntil(
    caches.keys()
      .then((keys) => Promise.all(
        keys.filter((key) => key.startsWith('vertexstock-auto-') && key !== CACHE_NAME)
          .map((key) => caches.delete(key)),
      ))
      .then(() => self.clients.claim()),
  );
});

self.addEventListener('fetch', (event) => {
  if (event.request.method !== 'GET' || new URL(event.request.url).origin !== self.location.origin) {
    return;
  }
  event.respondWith(
    caches.match(event.request, { ignoreSearch: true }).then((cached) => {
      if (cached) return cached;
      return fetch(event.request).then((response) => {
        if (response.ok && response.type === 'basic') {
          const copy = response.clone();
          caches.open(CACHE_NAME).then((cache) => cache.put(event.request, copy));
        }
        return response;
      }).catch(() => {
        if (event.request.mode === 'navigate') return caches.match('./index.html');
        return new Response('', { status: 503, statusText: 'Offline and resource is not cached' });
      });
    }),
  );
});
