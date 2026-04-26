// Registers the service worker once the document is ready.
document.addEventListener("DOMContentLoaded", () => {
  if (!("serviceWorker" in navigator)) return;
  navigator.serviceWorker
    .register("/static/pwa/sw.js")
    .catch((err) => console.error("pwa: SW registration failed", err));
});
