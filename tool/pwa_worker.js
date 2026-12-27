// Generated with the static release files. Never store API requests or user data.
const prefix = 'calendario-shell:' + self.registration.scope + ':';
const version = prefix + __VERSION__;
const urls = new Set(__FILES__.map(path => new URL(path, self.registration.scope).href));
const index = new URL('index.html', self.registration.scope).href;

self.addEventListener('install', event => {
  event.waitUntil((async () => {
    const cache = await caches.open(version);
    await cache.addAll([...urls].map(url => new Request(url, {cache: 'reload'})));
  })());
});

// Wait for old tabs to close before switching releases.
self.addEventListener('activate', event => {
  event.waitUntil((async () => {
    for (const key of await caches.keys()) {
      if (key.startsWith(prefix) && key !== version) await caches.delete(key);
    }
    await self.clients.claim();
  })());
});

self.addEventListener('fetch', event => {
  const request = event.request;
  if (request.method !== 'GET' || request.headers.has('range')) return;
  const url = new URL(request.url);
  url.hash = '';
  if (request.mode === 'navigate') url.search = '';
  const key = url.href === self.registration.scope ? index : url.href;
  if (!urls.has(key)) return;
  event.respondWith((async () => {
    const cached = await caches.match(key, {cacheName: version});
    return cached || fetch(request);
  })());
});
