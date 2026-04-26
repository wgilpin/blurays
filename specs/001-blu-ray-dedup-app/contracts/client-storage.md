# Client-side Storage Contract: IndexedDB

The browser maintains an offline mirror of the server catalogue + wanted list so that shop-check matching works without connectivity (per FR-008, FR-015). This document is the authoritative contract for the IndexedDB layout consumed by `catalogue-cache.js` and `offline-match.js`.

---

## Database

- **Name**: `blurays`
- **Version**: `1` (bump on schema change; trigger `onupgradeneeded`)

## Object stores

### `catalogue_snapshot`

- **KeyPath**: `key` (string)
- **Composite key format**: `"${tmdb_id}:${format}"`

**Record shape**:

```ts
type CatalogueRecord = {
  key: string;               // e.g. "27205:bluray"
  tmdb_id: number;
  format: 'dvd' | 'bluray';
  canonical_title: string;
  release_year: number;
};
```

### `wanted_snapshot`

- **KeyPath**: `tmdb_id` (number)

**Record shape**:

```ts
type WantedRecord = {
  tmdb_id: number;           // primary key
  canonical_title: string;
  release_year: number;
};
```

### `meta`

- **KeyPath**: `key` (string)

**Record shapes**:

```ts
{ key: 'snapshot_version', value: string }       // mirrors server's `version` field
{ key: 'snapshot_generated_at', value: string }  // server-issued ISO-8601
{ key: 'snapshot_synced_at', value: string }     // client-issued ISO-8601 of last successful sync
```

---

## Sync protocol (client side)

`catalogue-cache.js` exports `syncSnapshot()`:

1. Fetch `/api/catalogue/snapshot` with `If-None-Match: <stored snapshot_version>`.
2. If `304 Not Modified`: update `meta.snapshot_synced_at` only.
3. If `200 OK`: open a single IndexedDB transaction over `catalogue_snapshot`, `wanted_snapshot`, and `meta`:
   - `clear()` both snapshot stores.
   - Bulk `put()` each entry (with composite key for catalogue) / wanted record.
   - Update all three `meta` rows.
   - Commit transaction. (Transaction-level atomicity guarantees the snapshot replace is all-or-nothing.)
4. On any error: log via `console.error`, leave existing snapshot in place, return `{status: 'failed', reason}`.

Triggered on:
- `DOMContentLoaded` for `/`, `/shop-check`, `/catalogue`, `/wanted`.
- The `catalogue-changed` and `wanted-changed` HTMX events fired after edits.
- Manual "Sync now" button on `/catalogue`.

---

## Match protocol (client side)

`offline-match.js` exports `bucketSpines(recognisedResponse)`:

Inputs:
- `recognisedResponse`: the `/api/recognise` response JSON.

Algorithm:
1. Open a read-only IndexedDB transaction over `catalogue_snapshot` and `wanted_snapshot`.
2. For each spine in `recognisedResponse.spines`:
   - If `tmdb_id == null` → push to `unrecognised`.
   - Else look up `${tmdb_id}:bluray` in `catalogue_snapshot`.
     - Found → push to `owned_bluray`. (Format upgrade is not flagged here; the bucket itself signals it.)
   - Else look up `${tmdb_id}:dvd` in `catalogue_snapshot`.
     - Found → push to `owned_dvd`.
   - Else push to `not_owned`.
   - In all "not owned" cases, also look up `tmdb_id` in `wanted_snapshot`. If hit → set `wanted = true` on the result entry.

Output:

```ts
type ShopCheckResult = {
  owned_bluray: BucketEntry[];
  owned_dvd:    BucketEntry[];
  not_owned:    BucketEntry[];
  unrecognised: UnrecognisedEntry[];
  snapshot_synced_at: string;     // from meta, for staleness display
};

type BucketEntry = {
  tmdb_id: number;
  canonical_title: string;
  release_year: number;
  raw_title: string;              // what the model saw on the spine
  confidence: 'high' | 'medium' | 'low';
  format_guess: 'dvd' | 'bluray' | null;
  wanted: boolean;
};
```

`bucketSpines()` returns synchronously after the transaction resolves; the caller renders the result into the page.

---

## Storage budget

- Catalogue ≤ 100 entries × ~80 bytes each → ~8 KB.
- Wanted list ≤ 50 entries × ~80 bytes each → ~4 KB.
- Meta: <1 KB.

Total well under any browser's IndexedDB quota. No eviction strategy required.

---

## Failure modes

| Condition | Behaviour |
| --------- | --------- |
| IndexedDB unavailable (incognito, browser quirk) | `catalogue-cache.js` logs and disables offline match. Shop check falls back to a server-side lookup endpoint (NOT IMPLEMENTED in v1; will surface "offline matching unavailable on this device" to the user). |
| Snapshot empty (first launch, never synced) | Shop check page disables submit until first sync completes. |
| Snapshot stale (>30 days since `snapshot_synced_at`) | Shop check page shows a non-blocking warning banner. |
