// Page glue for /shop-check: camera + library upload, offline match, render.
import { syncSnapshot } from "/static/js/catalogue-cache.js";
import { bucketSpines } from "/static/js/offline-match.js";
import { bindCameraButtons, uploadPhoto } from "/static/js/camera.js";

const els = {
  syncStatus: document.getElementById("sync-status"),
  progress: document.getElementById("progress"),
  error: document.getElementById("error"),
  result: document.getElementById("result-container"),
  buckets: {
    owned_bluray: document.getElementById("bucket-owned-bluray"),
    owned_dvd: document.getElementById("bucket-owned-dvd"),
    not_owned: document.getElementById("bucket-not-owned"),
    unrecognised: document.getElementById("bucket-unrecognised"),
  },
};

async function refreshSync() {
  try {
    const r = await syncSnapshot();
    if (r.status === "updated") {
      els.syncStatus.textContent = `Catalogue synced (version ${r.version}).`;
    } else if (r.status === "unchanged") {
      els.syncStatus.textContent = "Catalogue snapshot up to date.";
    } else {
      els.syncStatus.textContent = "Sync skipped (offline?).";
    }
  } catch (err) {
    console.error("shop-check: sync failed", err);
    els.syncStatus.textContent = "Sync failed; using cached snapshot.";
  }
}

function renderBucket(elBucket, items, isUnrecognised = false) {
  const ul = elBucket.querySelector("ul");
  ul.innerHTML = "";
  if (!items.length) {
    elBucket.hidden = true;
    return;
  }
  for (const item of items) {
    const li = document.createElement("li");
    if (item.wanted) li.classList.add("wanted");

    if (isUnrecognised) {
      li.textContent = `${item.raw_title} (${item.confidence})`;
    } else {
      li.style.display = "flex";
      li.style.alignItems = "center";
      li.style.justifyContent = "space-between";
      li.style.gap = "12px";
      li.style.padding = "4px 0";

      const label = document.createElement("span");
      label.textContent = `${item.canonical_title}${item.release_year ? ` (${item.release_year})` : ""}`;
      if (item.wanted) {
        const star = document.createElement("span");
        star.textContent = " ★ wanted";
        star.style.color = "var(--wanted)";
        star.style.fontWeight = "600";
        label.appendChild(star);
      }
      li.appendChild(label);

      if (item.tmdb_id != null) {
        const select = document.createElement("select");
        select.style.marginLeft = "auto";
        select.style.padding = "2px 6px";
        select.style.fontSize = "12px";
        select.style.background = "var(--surface-container)";
        select.style.border = "1px solid var(--outline-variant)";

        const optPlaceholder = document.createElement("option");
        optPlaceholder.value = "";
        optPlaceholder.textContent = item.wanted ? "★ Wanted" : "Add to wishlist";
        optPlaceholder.selected = true;
        optPlaceholder.disabled = true;
        select.appendChild(optPlaceholder);

        const optThis = document.createElement("option");
        optThis.value = "this";
        const scannedFormatStr = item.format_guess === "bluray" ? "Blu-ray" : (item.format_guess === "dvd" ? "DVD" : "scanned format");
        optThis.textContent = `This format (${scannedFormatStr})`;
        select.appendChild(optThis);

        const optBluray = document.createElement("option");
        optBluray.value = "bluray";
        optBluray.textContent = "Blu-ray version";
        select.appendChild(optBluray);

        const optDvd = document.createElement("option");
        optDvd.value = "dvd";
        optDvd.textContent = "DVD version";
        select.appendChild(optDvd);

        const optAny = document.createElement("option");
        optAny.value = "any";
        optAny.textContent = "Any format";
        select.appendChild(optAny);

        select.addEventListener("change", async () => {
          const val = select.value;
          let targetFormat = null;
          if (val === "this") {
            targetFormat = item.format_guess || null;
          } else if (val === "bluray") {
            targetFormat = "bluray";
          } else if (val === "dvd") {
            targetFormat = "dvd";
          } else if (val === "any") {
            targetFormat = null;
          }

          try {
            const r = await fetch("/api/wanted", {
              method: "POST",
              headers: { "Content-Type": "application/json" },
              body: JSON.stringify({ tmdb_id: item.tmdb_id, format: targetFormat }),
            });
            if (r.ok || r.status === 409) {
              const body = await r.json();
              const { openDb } = await import("/static/js/catalogue-cache.js");
              const db = await openDb();
              const tx = db.transaction("wanted_snapshot", "readwrite");
              const store = tx.objectStore("wanted_snapshot");
              await new Promise((res, rej) => {
                const req = store.put({
                  tmdb_id: body.tmdb_id,
                  canonical_title: body.canonical_title,
                  release_year: body.release_year,
                  format: body.format,
                });
                req.onsuccess = () => res();
                req.onerror = () => rej(req.error);
              });

              if (window.currentRecognisedSpines) {
                const { bucketSpines } = await import("/static/js/offline-match.js");
                const bucketed = await bucketSpines(window.currentRecognisedSpines);
                render(bucketed);
              }
            }
          } catch (err) {
            console.error("shop-check: failed to update wishlist", err);
          }
        });

        li.appendChild(select);
      }
    }
    ul.appendChild(li);
  }
  elBucket.hidden = false;
}

function render(result) {
  els.result.hidden = false;
  renderBucket(els.buckets.owned_bluray, result.owned_bluray);
  renderBucket(els.buckets.owned_dvd, result.owned_dvd);
  renderBucket(els.buckets.not_owned, result.not_owned);
  renderBucket(els.buckets.unrecognised, result.unrecognised, true);
}

async function handleFile(file) {
  els.error.hidden = true;
  els.progress.hidden = false;
  els.result.hidden = true;
  try {
    const recognised = await uploadPhoto({ file, purpose: "shop_check" });
    window.currentRecognisedSpines = recognised;
    const bucketed = await bucketSpines(recognised);
    render(bucketed);
  } catch (err) {
    console.error("shop-check: failed", err);
    els.error.hidden = false;
    els.error.textContent = "Recognition failed. Try again.";
  } finally {
    els.progress.hidden = true;
  }
}

document.addEventListener("DOMContentLoaded", () => {
  refreshSync();
  bindCameraButtons({
    buttonId: "btn-camera",
    fileInputId: "file-camera",
    onPicked: handleFile,
  });
  bindCameraButtons({
    buttonId: "btn-library",
    fileInputId: "file-library",
    onPicked: handleFile,
  });
});
