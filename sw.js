const version = 'framepick-v1.0.0';
const files = [
  'index.html', 'app.webmanifest', 'icon-192.png', 'icon-512.png',
  'site.css', 'app.css', 'samples.js', 'site.js', 'studio.js', 'app.js', 'tools.js',
  'burst.webp', 'pilot-a.webp', 'pilot-b.webp', 'send_brief.py'
];
const urls = files.map(file => new URL(file, self.registration.scope).href);

self.addEventListener('install', event => {
  event.waitUntil((async () => {
    const cache = await caches.open(version);
    await cache.addAll(urls.map(url => new Request(url, {cache:'reload'})));
    await self.skipWaiting();
  })());
});
self.addEventListener('activate', event => {
  event.waitUntil((async () => {
    for (const key of await caches.keys()) {
      if (key.startsWith('framepick-v') && key !== version) await caches.delete(key);
    }
    await self.clients.claim();
  })());
});
self.addEventListener('fetch', event => {
  const request = event.request;
  if (request.method !== 'GET') return;
  const url = new URL(request.url);
  url.hash = '';
  if (url.href === self.registration.scope) url.pathname += 'index.html';
  if (!urls.includes(url.href)) return;
  event.respondWith(caches.open(version).then(async cache => (await cache.match(url.href)) || fetch(request)));
});
