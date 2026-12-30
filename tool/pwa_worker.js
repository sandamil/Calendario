// Generated with the static release files. Never store API requests or user data.
const prefix = 'calendario-shell:' + self.registration.scope + ':';
const version = prefix + __VERSION__;
const urls = new Set(__FILES__.map(path => new URL(path, self.registration.scope).href));
const index = new URL('index.html', self.registration.scope).href;

self.addEventListener('install', event => {
  event.waitUntil((async () => {
    const cache = await caches.open(version);
    // Los tutoriales se guardan bajo demanda. Un GIF no bloquea la instalación.
    await cache.addAll([...urls].filter(url => !url.endsWith('.gif')).map(url => new Request(url, {cache: 'reload'})));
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
    if (cached) return cached;
    const response = await fetch(request);
    if (response.ok && key.endsWith('.gif')) {
      try { await (await caches.open(version)).put(key, response.clone()); }
      catch (_) { /* La agenda sigue disponible si no queda cuota. */ }
    }
    return response;
  })());
});

// Solo se sustituye el worker tras una acción explícita en la única pestaña.
self.addEventListener('message', event => {
  if (event.data !== 'apply-calendar-update') return;
  event.waitUntil((async () => {
    const windows = (await self.clients.matchAll({type:'window', includeUncontrolled:true}))
      .filter(client => client.url.startsWith(self.registration.scope));
    if (windows.length !== 1 || windows[0].id !== event.source?.id) {
      event.source?.postMessage('calendar-other-tabs');
      return;
    }
    await self.skipWaiting();
  })());
});

self.addEventListener('push', event => {
  let id;
  try { id = event.data?.json()?.id; } catch { return; }
  if (typeof id !== 'string' || !/^[a-zA-Z0-9_-]{1,32}$/.test(id)) return;
  event.waitUntil(self.registration.showNotification('Calendario', {
    body: ({agenda:'Tienes un recordatorio en tu agenda.',swap:'Hay novedades en tus cambios de turno.',invite:'Revisa los permisos de tus calendarios compartidos.',change:'Se ha actualizado un calendario compartido.'})[id.split('_')[0]] || 'Hay novedades en Calendario. Abre la app para consultarlas.',
    tag: 'calendario-' + id,
    icon: new URL('favicon.png', self.registration.scope).href,
  }));
});
self.addEventListener('notificationclick', event => {
  event.notification.close();
  event.waitUntil((async () => {
    const windows = await self.clients.matchAll({type:'window'});
    const app = windows.find(w => w.url.startsWith(self.registration.scope));
    if (app) return app.focus();
    return self.clients.openWindow(self.registration.scope);
  })());
});
