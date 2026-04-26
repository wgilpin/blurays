// Hand-written service worker (no Workbox, per research §R6).
const SHELL_CACHE = "blurays-shell-v1";
const SNAPSHOT_CACHE = "blurays-snapshot-v1";

const SHELL_URLS = [
  "/",
  "/static/css/app.css",
  "/static/js/pwa-register.js",
  "/static/js/camera.js",
  "/static/js/catalogue-cache.js",
  "/static/js/offline-match.js",
  "/static/pwa/manifest.webmanifest",
];

self.addEventListener("install", (event) => {
  event.waitUntil(
    caches.open(SHELL_CACHE).then((cache) =>
      cache.addAll(SHELL_URLS).catch((err) => {
        console.error("sw: shell precache failed", err);
      })
    )
  );
  self.skipWaiting();
});

self.addEventListener("activate", (event) => {
  event.waitUntil(
    caches.keys().then((keys) =>
      Promise.all(
        keys
          .filter((k) => k !== SHELL_CACHE && k !== SNAPSHOT_CACHE)
          .map((k) => caches.delete(k))
      )
    )
  );
  self.clients.claim();
});

self.addEventListener("fetch", (event) => {
  const { request } = event;
  if (request.method !== "GET") return;

  const url = new URL(request.url);

  if (url.pathname === "/api/catalogue/snapshot") {
    event.respondWith(staleWhileRevalidate(request));
    return;
  }

  if (SHELL_URLS.includes(url.pathname)) {
    event.respondWith(
      caches.match(request).then((cached) => cached || fetch(request))
    );
  }
});

async function staleWhileRevalidate(request) {
  const cache = await caches.open(SNAPSHOT_CACHE);
  const cached = await cache.match(request);
  const network = fetch(request)
    .then((response) => {
      if (response && response.status === 200) {
        cache.put(request, response.clone());
      }
      return response;
    })
    .catch((err) => {
      console.error("sw: snapshot fetch failed", err);
      return cached;
    });
  return cached || network;
}
