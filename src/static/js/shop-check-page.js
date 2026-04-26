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

function renderBucket(elBucket, items, formatter) {
  const ul = elBucket.querySelector("ul");
  ul.innerHTML = "";
  if (!items.length) {
    elBucket.hidden = true;
    return;
  }
  for (const item of items) {
    const li = document.createElement("li");
    li.textContent = formatter(item);
    if (item.wanted) li.classList.add("wanted");
    ul.appendChild(li);
  }
  elBucket.hidden = false;
}

function render(result) {
  els.result.hidden = false;
  const filmFormatter = (e) =>
    `${e.canonical_title}${e.release_year ? ` (${e.release_year})` : ""}` +
    (e.wanted ? "  ★ wanted" : "");
  renderBucket(els.buckets.owned_bluray, result.owned_bluray, filmFormatter);
  renderBucket(els.buckets.owned_dvd, result.owned_dvd, filmFormatter);
  renderBucket(els.buckets.not_owned, result.not_owned, filmFormatter);
  renderBucket(
    els.buckets.unrecognised,
    result.unrecognised,
    (u) => `${u.raw_title} (${u.confidence})`
  );
}

async function handleFile(file) {
  els.error.hidden = true;
  els.progress.hidden = false;
  els.result.hidden = true;
  try {
    const recognised = await uploadPhoto({ file, purpose: "shop_check" });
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
