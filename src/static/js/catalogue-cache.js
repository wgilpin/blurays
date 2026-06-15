// IndexedDB layer for the offline catalogue snapshot.
// Contract: specs/001-blu-ray-dedup-app/contracts/client-storage.md
const DB_NAME = "blurays";
const DB_VERSION = 1;
const STORE_CATALOGUE = "catalogue_snapshot";
const STORE_WANTED = "wanted_snapshot";
const STORE_META = "meta";

export function openDb() {
  return new Promise((resolve, reject) => {
    if (!("indexedDB" in window)) {
      reject(new Error("indexeddb_unavailable"));
      return;
    }
    const req = indexedDB.open(DB_NAME, DB_VERSION);
    req.onupgradeneeded = () => {
      const db = req.result;
      if (!db.objectStoreNames.contains(STORE_CATALOGUE)) {
        db.createObjectStore(STORE_CATALOGUE, { keyPath: "key" });
      }
      if (!db.objectStoreNames.contains(STORE_WANTED)) {
        db.createObjectStore(STORE_WANTED, { keyPath: "tmdb_id" });
      }
      if (!db.objectStoreNames.contains(STORE_META)) {
        db.createObjectStore(STORE_META, { keyPath: "key" });
      }
    };
    req.onsuccess = () => resolve(req.result);
    req.onerror = () => reject(req.error || new Error("indexeddb_open_failed"));
  });
}

function awaitTx(tx) {
  return new Promise((resolve, reject) => {
    tx.oncomplete = () => resolve();
    tx.onerror = () => reject(tx.error);
    tx.onabort = () => reject(tx.error || new Error("tx_aborted"));
  });
}

export async function readSnapshotMeta() {
  const db = await openDb();
  return new Promise((resolve, reject) => {
    const tx = db.transaction(STORE_META, "readonly");
    const store = tx.objectStore(STORE_META);
    const out = {};
    const cursorReq = store.openCursor();
    cursorReq.onsuccess = () => {
      const cursor = cursorReq.result;
      if (cursor) {
        out[cursor.value.key] = cursor.value.value;
        cursor.continue();
      } else {
        resolve(out);
      }
    };
    cursorReq.onerror = () => reject(cursorReq.error);
  });
}

export async function syncSnapshot() {
  const meta = await readSnapshotMeta().catch(() => ({}));
  const headers = {};
  if (meta.snapshot_version) headers["If-None-Match"] = meta.snapshot_version;

  let response;
  try {
    response = await fetch("/api/catalogue/snapshot", { headers });
  } catch (err) {
    console.error("syncSnapshot: network error", err);
    return { status: "failed", reason: "network" };
  }

  if (response.status === 304) {
    await writeMeta({ snapshot_synced_at: new Date().toISOString() });
    return { status: "unchanged" };
  }
  if (!response.ok) {
    console.error("syncSnapshot: bad status", response.status);
    return { status: "failed", reason: "http_" + response.status };
  }

  const payload = await response.json();
  await replaceSnapshot(payload);
  return { status: "updated", version: payload.version };
}

async function writeMeta(partial) {
  const db = await openDb();
  const tx = db.transaction(STORE_META, "readwrite");
  const store = tx.objectStore(STORE_META);
  for (const [key, value] of Object.entries(partial)) {
    store.put({ key, value });
  }
  await awaitTx(tx);
}

async function replaceSnapshot(payload) {
  const db = await openDb();
  const tx = db.transaction(
    [STORE_CATALOGUE, STORE_WANTED, STORE_META],
    "readwrite"
  );
  const cat = tx.objectStore(STORE_CATALOGUE);
  const want = tx.objectStore(STORE_WANTED);
  const meta = tx.objectStore(STORE_META);

  cat.clear();
  want.clear();

  for (const e of payload.entries || []) {
    cat.put({
      key: e.id,
      id: e.id,
      tmdb_id: e.tmdb_id,
      format: e.format,
      canonical_title: e.canonical_title,
      release_year: e.release_year,
    });
  }
  for (const w of payload.wanted || []) {
    want.put({
      tmdb_id: w.tmdb_id,
      canonical_title: w.canonical_title,
      release_year: w.release_year,
      format: w.format,
    });
  }
  meta.put({ key: "snapshot_version", value: payload.version });
  meta.put({ key: "snapshot_generated_at", value: payload.generated_at });
  meta.put({ key: "snapshot_synced_at", value: new Date().toISOString() });

  await awaitTx(tx);
}
