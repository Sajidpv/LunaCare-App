/*
 * Offline support. scripts/postbuild.mjs fills in the list of every built file and its
 * hash. Only the app's own files are cached: her data never passes through here.
 */
const VERSION = '__VERSION__';
const FILES = __FILES__;
const CACHE = `thinkal-${VERSION}`;

self.addEventListener('install', (event) => {
  event.waitUntil(
    caches.open(CACHE).then((cache) => cache.addAll(FILES.map((url) => new Request(url, { cache: 'reload' })))),
  );
});

// A new version takes over only when she taps Refresh.
self.addEventListener('message', (event) => {
  if (event.data === 'skipWaiting') self.skipWaiting();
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
  const options = { ignoreSearch: true, ignoreVary: true };
  const found = await cache.match(request, options);
  if (found) return found;
  // A page address without its file name, whether opened or looked up.
  if (request.mode === 'navigate' || new URL(request.url).pathname.endsWith('/')) {
    const path = new URL(request.url).pathname.replace(/\/?$/, '/');
    const page =
      (await cache.match(`${path}index.html`, options)) ??
      (request.mode === 'navigate' ? await cache.match('/index.html', options) : undefined);
    if (page) return page;
  }
  return fetch(request);
}

async function head(request) {
  const found = await respond(new Request(request.url));
  return new Response(null, { status: found.status, headers: found.headers });
}

self.addEventListener('fetch', (event) => {
  const { request } = event;
  if (new URL(request.url).origin !== self.location.origin) return;
  // The router asks with HEAD whether a page exists before preparing it.
  if (request.method === 'HEAD') event.respondWith(head(request));
  else if (request.method === 'GET') event.respondWith(respond(request));
});
