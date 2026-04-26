# HTTP API Contract: Blu-ray / DVD Charity Shop Dedup App

The FastAPI service exposes two surfaces:

1. **HTML routes** (server-rendered, HTMX-aware): for the user's browser.
2. **JSON API routes** (`/api/...`): consumed by the page-level JS (`offline-match.js`, `catalogue-cache.js`, `camera.js`).

All JSON payloads are described as Pydantic-shaped records. Errors follow `{"error": "<machine-code>", "detail": "<human-text>"}` with appropriate HTTP status. All endpoints log entry/exit and any caught exception (Constitution VI).

---

## HTML routes

| Method | Path | Renders | Purpose |
| ------ | ---- | ------- | ------- |
| GET | `/` | `home.html` | Landing page: links to shop check, catalogue, wanted. Service worker registration. |
| GET | `/shop-check` | `shop_check.html` | Camera/file-picker page; on submit, JS calls `/api/recognise` then runs offline match. |
| GET | `/catalogue` | `catalogue.html` | List + edit catalogue entries. Triggers a snapshot sync on load. |
| GET | `/catalogue/seed` | `catalogue_seed.html` | Multi-photo upload page for the seed flow; results are reviewable before commit. |
| GET | `/wanted` | `wanted.html` | List + add + remove wanted entries. |

HTMX endpoints used inside those pages (return HTML fragments):

| Method | Path | Returns | Purpose |
| ------ | ---- | ------- | ------- |
| POST | `/catalogue/edit/{entry_id}` | `<tr>` fragment | Inline edit a catalogue row (format change, year correction). |
| DELETE | `/catalogue/edit/{entry_id}` | empty 200 + `HX-Trigger: catalogue-changed` | Remove a catalogue row. |
| POST | `/wanted/add` | `<tr>` fragment | Add a wanted entry (form submits TMDB ID). |
| DELETE | `/wanted/{entry_id}` | empty 200 + `HX-Trigger: wanted-changed` | Remove a wanted entry. |
| GET | `/tmdb/search` | option list fragment | Live-search TMDB titles from the wanted-add form (debounced HTMX). |

---

## JSON API routes

### `POST /api/recognise`

Accepts a multipart photo upload, returns recognised + canonicalised spines.

**Request**: `multipart/form-data`
- `photo`: file (JPEG/PNG, ≤ 8 MB).
- `purpose`: `"seed"` or `"shop_check"` (form field).

**Response 200**: `application/json`

```json
{
  "spines": [
    {
      "raw_title": "Inception",
      "year_guess": 2010,
      "format_guess": "bluray",
      "confidence": "high",
      "tmdb_id": 27205,
      "canonical_title": "Inception",
      "release_year": 2010
    },
    {
      "raw_title": "Bourne Trilogy Box Set",
      "year_guess": null,
      "format_guess": "dvd",
      "confidence": "medium",
      "tmdb_id": null,
      "canonical_title": null,
      "release_year": null
    }
  ],
  "unrecognised": [
    { "reason": "non_film", "raw_text": "<CD spine fragment>" }
  ],
  "audit_id": "9b3c..."
}
```

`tmdb_id == null` means canonicalisation failed; client treats the spine as `unrecognised` for bucketing (per R3 / R5).

**Response 4xx**: `400` if photo missing/too large; `415` if content type unsupported.
**Response 5xx**: `502` if Gemini call fails after one retry; `504` if total time exceeds 30s.

**Logging** (per Constitution VI): photo size, model name, Gemini status, spine count, TMDB lookups, total duration. Logged regardless of success/failure.

---

### `GET /api/catalogue/snapshot`

Returns the full catalogue + wanted list for IndexedDB sync.

**Request**: no body.

**Response 200**: `application/json`

```json
{
  "version": "v1-2026-04-26T13:00:00Z-h3a9",
  "generated_at": "2026-04-26T13:00:00Z",
  "entries": [
    { "tmdb_id": 27205, "format": "bluray", "canonical_title": "Inception", "release_year": 2010 },
    { "tmdb_id": 680, "format": "dvd", "canonical_title": "Pulp Fiction", "release_year": 1994 }
  ],
  "wanted": [
    { "tmdb_id": 155, "canonical_title": "The Dark Knight", "release_year": 2008 }
  ]
}
```

`version` is `v1-<generated_at>-<short hash of entries>`. The client compares it against its stored `meta.snapshot_version` to decide whether to replace its IndexedDB stores.

**Caching headers**: `Cache-Control: no-cache, must-revalidate` plus `ETag: <version>`. The service worker uses stale-while-revalidate.

---

### `POST /api/catalogue/replace`

Atomic full re-seed. Replaces every catalogue entry.

**Request**: `application/json`

```json
{
  "entries": [
    { "tmdb_id": 27205, "format": "bluray", "source_confidence": "high" },
    { "tmdb_id": 680, "format": "dvd", "source_confidence": "medium" }
  ]
}
```

`canonical_title` and `release_year` are NOT required — server fetches them from TMDB at write time so the snapshot stays canonical.

**Response 200**:

```json
{ "replaced": 42, "snapshot_version": "v1-..." }
```

**Response 4xx**: `400` for malformed entries, duplicate `(tmdb_id, format)` pairs, or unknown `tmdb_id`.

**Implementation note**: single Postgres transaction wrapping `DELETE FROM catalogue_entries; INSERT ... RETURNING ...`. The response includes the new snapshot version so the client can immediately resync.

---

### `POST /api/catalogue/entry`

Add a single catalogue entry (used during catalogue review or manual addition).

**Request**: `application/json`

```json
{ "tmdb_id": 27205, "format": "bluray", "source_confidence": "high" }
```

**Response 201**: full row including server-generated `id` and `canonical_title`/`release_year` fetched from TMDB.

**Response 409**: duplicate `(tmdb_id, format)`.

---

### `PATCH /api/catalogue/entry/{id}`

Edit a single catalogue entry. Only `format` is editable (correcting a misdetected DVD/Blu-ray label is the realistic case).

**Request**: `application/json`

```json
{ "format": "dvd" }
```

**Response 200**: updated row.

---

### `DELETE /api/catalogue/entry/{id}`

Remove a catalogue entry.

**Response 204**: no body.

---

### `GET /api/wanted`

Return the wanted list as JSON (also embedded in `/api/catalogue/snapshot`; this endpoint is for the wanted-list page).

**Response 200**:

```json
{
  "wanted": [
    { "id": "...", "tmdb_id": 155, "canonical_title": "The Dark Knight", "release_year": 2008 }
  ]
}
```

---

### `POST /api/wanted`

Add a wanted entry.

**Request**: `application/json`

```json
{ "tmdb_id": 155 }
```

Server fetches canonical title/year from TMDB.

**Response 201**: full row.
**Response 409**: already on wanted list.

---

### `DELETE /api/wanted/{id}`

Remove a wanted entry.

**Response 204**.

---

### `GET /api/tmdb/search?q=<query>&year=<optional>`

Proxy TMDB search for the wanted-add picker (avoids exposing the TMDB API key client-side).

**Response 200**:

```json
{
  "results": [
    { "tmdb_id": 155, "title": "The Dark Knight", "release_year": 2008 },
    { "tmdb_id": 49026, "title": "The Dark Knight Rises", "release_year": 2012 }
  ]
}
```

Results limited to 10. No paging.

---

## Cross-cutting

- **CORS**: not enabled. The PWA is served from the same origin as the API.
- **Auth**: none in v1. The app is gated by Cloudflare tunnel access at the infra layer (per spec FR-023).
- **Rate limiting**: none in v1. Single user.
- **Versioning**: routes are unversioned (`/api/...`, not `/api/v1/...`); no compatibility guarantees in a personal prototype.
