/*
 * Offline support, at the same address and with the same cache names as the Next.js build's
 * worker, so that it takes over from it: people who have the old app get "New version ready".
 * tool/postbuild.dart fills in the list of files and its hash.
 *
 * CORE is saved at install. REST (the drawing engine that this browser does not use) is
 * saved when it is first asked for. Her data never passes through here.
 */
const VERSION = '__VERSION__';
const CORE = __CORE__;
const REST = __REST__;
const CACHE = `thinkal-${VERSION}`;

self.addEventListener('install', (event) => {
  event.waitUntil(
    caches.open(CACHE).then((cache) => cache.addAll(CORE.map((url) => new Request(url, { cache: 'reload' })))),
  );
});

// A new version takes over only when she taps Refresh.
// On a first visit the engine was downloaded before this worker was there to keep it, so the
// page names what it loaded and the engine's files among those are saved now.
self.addEventListener('message', (event) => {
  if (event.data === 'skipWaiting') self.skipWaiting();
  const keep = event.data?.keep;
  if (Array.isArray(keep)) event.waitUntil(caches.open(CACHE).then((cache) => cache.addAll(keep.filter((url) => REST.includes(url)))));
});

self.addEventListener('activate', (event) => {
  event.waitUntil(
    caches.keys().then((names) =>
      Promise.all(names.filter((n) => n.startsWith('thinkal-') && n !== CACHE).map((n) => caches.delete(n))),
    ),
  );
});

async function respond(request) {
  const cache = await caches.open(CACHE);
  // Every page is the one index.html; the app itself says 404.
  if (request.mode === 'navigate') return (await cache.match('/index.html')) ?? fetch(request);
  const found = await cache.match(request, { ignoreSearch: true, ignoreVary: true });
  if (found) return found;
  const response = await fetch(request);
  if (response.ok && REST.includes(new URL(request.url).pathname)) await cache.put(request.url, response.clone());
  return response;
}

self.addEventListener('fetch', (event) => {
  const { request } = event;
  if (request.method !== 'GET' || new URL(request.url).origin !== self.location.origin) return;
  event.respondWith(respond(request));
});
