// Client-side bucketing: canonicalised spines × IndexedDB snapshot → ShopCheckResult.
// Match priority: tmdb_id when both sides have one, else normalised title.
// Contract: specs/001-blu-ray-dedup-app/contracts/client-storage.md
import { openDb, readSnapshotMeta } from "/static/js/catalogue-cache.js";

const STORE_CATALOGUE = "catalogue_snapshot";
const STORE_WANTED = "wanted_snapshot";

function awaitReq(req) {
  return new Promise((resolve, reject) => {
    req.onsuccess = () => resolve(req.result);
    req.onerror = () => reject(req.error);
  });
}

function normaliseTitle(s) {
  return String(s || "")
    .toLowerCase()
    .replace(/[^\w\s]+/g, " ")
    .replace(/\s+/g, " ")
    .trim();
}

async function loadAll(store) {
  const out = [];
  return new Promise((resolve, reject) => {
    const cursorReq = store.openCursor();
    cursorReq.onsuccess = () => {
      const cursor = cursorReq.result;
      if (cursor) {
        out.push(cursor.value);
        cursor.continue();
      } else {
        resolve(out);
      }
    };
    cursorReq.onerror = () => reject(cursorReq.error);
  });
}

export async function bucketSpines(recognisedResponse) {
  const db = await openDb();
  const tx = db.transaction([STORE_CATALOGUE, STORE_WANTED], "readonly");
  const cat = tx.objectStore(STORE_CATALOGUE);
  const want = tx.objectStore(STORE_WANTED);

  const catRows = await loadAll(cat);
  const wantedRows = await loadAll(want);

  const byTmdb = new Map();
  const byTitle = new Map();
  for (const e of catRows) {
    if (e.tmdb_id != null) byTmdb.set(`${e.tmdb_id}:${e.format}`, e);
    byTitle.set(`${normaliseTitle(e.canonical_title)}:${e.format}`, e);
  }
  const wantedByTmdb = new Map();
  const wantedByTitle = new Map();
  for (const w of wantedRows) {
    if (w.tmdb_id != null) {
      wantedByTmdb.set(w.tmdb_id, w);
    }
    if (w.canonical_title) {
      wantedByTitle.set(normaliseTitle(w.canonical_title), w);
    }
  }

  const result = {
    owned_bluray: [],
    owned_dvd: [],
    not_owned: [],
    unrecognised: [],
    snapshot_synced_at: null,
  };

  for (const spine of recognisedResponse.spines || []) {
    const tmdbId = spine.tmdb_id;
    const canonTitle = spine.canonical_title || spine.raw_title;
    const releaseYear = spine.release_year || null;

    if (!canonTitle && tmdbId == null) {
      result.unrecognised.push({
        raw_title: spine.raw_title,
        confidence: spine.confidence,
      });
      continue;
    }

    const norm = normaliseTitle(canonTitle);

    function lookup(fmt) {
      if (tmdbId != null) {
        const hit = byTmdb.get(`${tmdbId}:${fmt}`);
        if (hit) return hit;
      }
      return byTitle.get(`${norm}:${fmt}`);
    }

    const blurayHit = lookup("bluray");
    const dvdHit = lookup("dvd");
    const isOwned = !!(blurayHit || dvdHit);

    const wantedEntry = (tmdbId != null) ? wantedByTmdb.get(tmdbId) : wantedByTitle.get(norm);
    let wantedMatch = false;
    if (wantedEntry) {
      const wantedFormat = wantedEntry.format;
      if (!wantedFormat) {
        wantedMatch = !isOwned;
      } else if (wantedFormat === "bluray") {
        wantedMatch = (spine.format_guess === "bluray") && !blurayHit;
      } else if (wantedFormat === "dvd") {
        wantedMatch = (spine.format_guess === "dvd") && !dvdHit;
      }
    }

    const entry = {
      tmdb_id: tmdbId,
      canonical_title: canonTitle,
      release_year: releaseYear,
      raw_title: spine.raw_title,
      confidence: spine.confidence,
      format_guess: spine.format_guess,
      wanted: wantedMatch && !isOwned,
    };

    if (blurayHit) result.owned_bluray.push(entry);
    else if (dvdHit) result.owned_dvd.push(entry);
    else result.not_owned.push(entry);
  }

  try {
    const meta = await readSnapshotMeta();
    result.snapshot_synced_at = meta.snapshot_synced_at || null;
  } catch (err) {
    console.error("offline-match: meta read failed", err);
  }

  return result;
}
