# Phase 0 Research: Blu-ray / DVD Charity Shop Dedup App

This document records the research-and-decision pass for the technical unknowns flowing out of [plan.md](./plan.md). Each item: what was decided, why, and what was rejected.

---

## R1. Vision model selection (Gemini 3-series)

**Decision**: Use `gemini-3-flash-preview` (Gemini 3 Flash) via the `google-genai` Python SDK, called with structured-output mode (`response_mime_type="application/json"` + JSON `response_schema`), `thinking_config=ThinkingConfig(thinking_budget=512)`, and `media_resolution="MEDIA_RESOLUTION_HIGH"`.

**Rationale**:
- Constitution mandates Gemini 3-series; 2-series is forbidden. The Flash tier hits the 10–20s latency budget for a single multipart photo and is the cheapest 3-series tier, which suits a low-volume personal app.
- The Pro tier would only be justified if Flash accuracy proved inadequate. The feasibility spike at [spike/test_recognition.py](../../spike/test_recognition.py) ran Flash against four real home-shelf photos with the proven prompt (R2) and produced clean structured output (latency ~5s/image, zero confident hallucinations, full titles read off spines including the long "MISSION: IMPOSSIBLE FALLOUT"-style ones). Picking Pro is unwarranted.
- Structured output (response schema) avoids the prompt-engineering tax of free-form JSON parsing and matches Constitution II (strong typing).
- `thinking_budget=512` lets the model spend a small reasoning budget per image (cheap; meaningful improvement over thinking-off for this pictorial task).
- `media_resolution=HIGH` is required for spine text to be readable at the model's input resolution; lower resolutions degrade OCR.

**Alternatives considered**:
- `gemini-3-pro`: rejected as premature; the spike validated Flash accuracy on real photos.
- Self-hosted vision model: rejected; constitution explicitly fixes the model family, and the user has neither GPU capacity nor an interest in maintaining one.
- Front-cover photography or barcode scanning: explicitly out of scope per spec; remains the v2 fallback if spine OCR ever stops being adequate.
- Higher `thinking_budget` (e.g. 2048): not warranted by spike results.

**Implementation note**: The `recognition.py` module calls Gemini once per photo. Logging at INFO records: photo size, model name, response status, count of returned spines, token usage from `response.usage_metadata`. No photo bytes are logged.

---

## R2. Recognition prompt and response schema

**Decision**: Adopt the prompt + JSON response schema proven by the feasibility spike at [spike/test_recognition.py](../../spike/test_recognition.py). `src/recognition.py` MUST treat that prompt as the source of truth — copy it verbatim and only edit it via deliberate prompt revision. Schema (per item):

```text
{
  title:      string                          # exact text from the spine, qualifiers preserved
  year:       integer | null                  # only if visibly printed; never inferred
  format:     "Blu-ray" | "DVD" | "unknown"   # 4K / UHD always = Blu-ray
  confidence: "high" | "medium" | "low"
}
```

Critical prompt rules (full text in the spike script):

- One entry per visible disc case; do NOT deduplicate adjacent identical-looking cases.
- Preserve every qualifier on the spine — season, series, volume, part, disc, collection numbers, subtitles. Do not silently drop trailing detail.
- Year is reported only if visibly printed; never inferred from model knowledge.
- Format detection: blue top stripe / "Blu-ray Disc" text / "4K" / "4K UHD" / "Ultra HD" / "4K Ultra HD" markings → `Blu-ray` (4K is always Blu-ray, never DVD); standard DVD case → `DVD`; otherwise `unknown`.
- Box sets: spine carries a single set name (e.g. "The Bourne Trilogy") → one entry under that name. Spine instead lists multiple individual films (compilation pack) → one entry with titles joined by `" / "` (e.g. `"Zero Dark Thirty / Lone Survivor / Green Zone"`).
- Format markings (DVD / Blu-ray / 4K / UHD) must NOT appear in the `title` field — they go in `format`.
- Ignore non-disc items (CDs, books, ornaments).
- Do NOT invent titles. Omit unreadable spines. False positives are worse than false negatives.

`src/recognition.py` post-processing translates the model's `format` field to the canonical DB format value: `Blu-ray` → `bluray`, `DVD` → `dvd`, `unknown` → `None` (the `format_guess` field on `RecognisedSpine` is `Literal["bluray", "dvd"] | None`).

**Rationale**:
- The spike validated this prompt on four real shelf photos: titles read accurately (uppercase as printed, qualifiers preserved), formats correctly tagged as Blu-ray/DVD, year correctly omitted when not visibly printed, no hallucinations. Latency ~5s per image. There is no need to reinvent the prompt design.
- The spec's three-tier confidence model (FR-021) maps directly onto the schema.
- The "do not invent" rule directly serves SC-005 (conservative on ownership claims) — false canonicalisation is the failure mode the app exists to prevent.
- Format extraction in the same call avoids a second round-trip and matches the spec's "should fall out of the same vision model call" feasibility flag.
- The compilation-pack joining rule (`" / "`) makes downstream box-set handling tractable: the canonicalisation step in `tmdb.py` can detect a `/`-joined title and either treat it as a single set entry (v1) or expand to constituents (deferred to v2 per spec assumption).

**Alternatives considered**:
- Two-pass (OCR → separate format classifier): rejected; doubles latency and cost for a model that can do both.
- Tesseract or another open OCR plus rule-based parsing: rejected; concept doc explicitly killed this path.
- Asking the model to canonicalise titles itself (e.g. "return the official film title"): rejected; that's TMDB's job, and giving the model that license invites hallucination.

---

## R3. TMDB canonicalisation strategy

**Decision**: For each `RecognisedSpine` with confidence `high` or `medium`, call TMDB `search/movie?query=<raw_title>&year=<year_guess>` (year omitted if absent). Take the top result if its title (case-folded, punctuation-stripped) is within Levenshtein distance ≤ 2 of the query OR the year matches exactly; otherwise mark the canonicalisation as failed and leave the spine in the `unrecognised` bucket of the result.

**Rationale**:
- TMDB's free tier is generous enough for a single-user app with ≤30 lookups per shop check.
- Strict matching (year-pinned) keeps false canonicalisation low, which directly supports SC-005 (conservative on ownership claims). If the system can't confidently canonicalise, it's better to leave the spine as `unrecognised` than to canonicalise wrongly and then false-positive an ownership claim.
- Levenshtein-2 with year tolerance handles minor OCR slips ("Inceptiom" → "Inception") without inviting wild matches.

**Alternatives considered**:
- TMDB find-by-imdb-id: rejected; we don't have IMDb IDs from spine OCR.
- Embedding-based fuzzy match across all TMDB titles: rejected; massive overkill at this scale, and doesn't provide year disambiguation cleanly.
- Caching TMDB responses indefinitely: deferred; TMDB rarely renames films, but a per-row TTL of "no expiry, manual invalidation" is fine for v1 (cache via the `recognition_audit_log` table).

**Implementation note**: TMDB API key in `TMDB_API_KEY` env var. `tmdb.py` module logs every call (Constitution VI).

---

## R4. Catalogue source-of-truth and offline sync

**Decision**: Postgres is the canonical store. The browser maintains an IndexedDB snapshot of the catalogue + wanted list, refreshed on:
1. Every successful page load of the home/shop-check page (cheap GET of `/api/catalogue/snapshot`).
2. Manual "sync now" button on the catalogue page.
3. Service worker background sync when connectivity returns (best-effort).

The snapshot is a single JSON document `{ version, generated_at, entries: [...], wanted: [...] }`. Replacement is atomic on the client (transaction on the IndexedDB store).

**Rationale**:
- Constitution mandates Postgres; spec mandates offline matching. The clean reconciliation is "Postgres is master, device caches a snapshot."
- A whole-snapshot replace is dramatically simpler than diff sync, and the spec deliberately rejects incremental updates as a maintenance model — the same reasoning applies to sync.
- A version stamp lets the offline-match code detect an out-of-date cache and warn the user (e.g. "you re-seeded 3 weeks ago, last device sync was before that").

**Alternatives considered**:
- Service-worker-only caching of `/api/catalogue/snapshot` GET: rejected; the matching code needs structured access (lookup by canonical title), which is what IndexedDB provides. Caching the response body means re-parsing on every match.
- IndexedDB as primary, Postgres as backup: rejected; multi-device futures would break, observability is harder, and the constitution fixes Postgres anyway.

---

## R5. Offline matching algorithm

**Decision**: After the recognition request returns from the server with canonical TMDB IDs (where available), the browser performs a pure lookup against the IndexedDB snapshot keyed by `tmdb_id`. For each recognised spine:
- If `tmdb_id` matches a catalogue entry on Blu-ray → bucket "owned on Blu-ray".
- If `tmdb_id` matches a catalogue entry on DVD only → bucket "owned on DVD".
- If no `tmdb_id` match → bucket "not owned".
- If the spine's canonicalisation failed (no `tmdb_id`) → bucket "unrecognised".
- Wanted list is checked separately by `tmdb_id`; a hit sets a flag on the result entry.

**Rationale**:
- All the fuzzy work (OCR, year disambiguation, edition collapsing) happens server-side during canonicalisation. The client-side step is therefore an exact ID lookup — fast, deterministic, easy to unit-test against a mocked IndexedDB.
- Edition collapsing (FR-005) is handled implicitly because TMDB has one ID per film regardless of cut.
- Conservative-on-ownership (FR-007, SC-005) falls out automatically: if canonicalisation failed (we don't know what film it is), we never claim ownership.

**Alternatives considered**:
- Client-side fuzzy matching against catalogue title strings: rejected; would re-implement TMDB resolution badly and undermine the conservative-ownership guarantee.

---

## R6. PWA installability requirements

**Decision**: Provide a `manifest.webmanifest` with: `name`, `short_name`, `start_url=/`, `display=standalone`, `theme_color`, `background_color`, two `purpose=any maskable` icons (192px and 512px PNG). Provide a service worker that pre-caches the app shell (`/`, `/static/css/app.css`, `/static/js/*`) and serves the catalogue-snapshot endpoint with a stale-while-revalidate strategy.

**Rationale**:
- These are the minimum requirements for Android Chrome to surface the install prompt.
- Pre-caching the shell makes the app launchable offline (the matching path doesn't need network for cached snapshots).
- Stale-while-revalidate on the snapshot keeps the device cache fresh without blocking page load.

**Alternatives considered**:
- Workbox: rejected; one hand-written `sw.js` of ~50 lines covers the prototype's needs without a build-step dependency.
- Capacitor / TWA / app-store distribution: explicitly out of scope per spec.

---

## R7. Photo upload mechanics

**Decision**: Multipart upload from the browser to `POST /api/recognise`. The browser optionally downscales (max 2048px on the long edge) and JPEG-compresses (quality 85) before upload via a small canvas-based helper in `camera.js`. Server accepts up to 8 MB per upload.

**Rationale**:
- Gemini 3 Flash accepts multimodal input directly; there's no need to host the image elsewhere first.
- Client-side downscale cuts upload time on shop Wi-Fi/4G dramatically while preserving spine readability at the 2048px target (typical phone photo is 4032×3024, ~8 MB; downscaled is ~600 KB).
- 8 MB server cap prevents accidental full-size uploads from blowing memory.

**Alternatives considered**:
- Full-resolution upload: rejected; latency cost outweighs accuracy gain at this scale.
- Server-side resize only: rejected; pushes upload bytes that we'll just throw away.

---

## R8. Photo retention

**Decision**: Photos are NOT persisted. The `/api/recognise` endpoint streams the upload to Gemini and discards. A short-lived (24h) on-disk cache keyed by content hash is kept ONLY in development mode (`DEBUG=true`) so the user can re-run a photo through an updated prompt during the feasibility spike. In production, no photos touch disk.

**Rationale**:
- Spec assumption: "Captured photos may be retained briefly for debugging and re-recognition during pipeline iteration but are not part of the long-term data model." The dev-only cache implements that assumption without leaking into the production data model.
- Avoids a backup obligation for image data and keeps the data model trivial.

**Alternatives considered**:
- Permanent photo storage for "trust building": rejected; the spec calls for retesting old photos, but device-side photo library already provides that (re-upload). No need for server-side storage.

---

## R9. Test database isolation

**Decision**: `docker-compose.yml` defines a `db-test` service: `postgres:16` on host port 55433, container port 5432, volume `tmpfs: /var/lib/postgresql/data`, separate password. `pyproject.toml` `[tool.pytest.ini_options]` sets `env = ["TEST_DATABASE_URL=postgresql+psycopg://test:test@localhost:55433/blurays_test"]`. The `pytest` `conftest.py` `db_session` fixture binds to `TEST_DATABASE_URL`, runs `Base.metadata.create_all` per test session, and rolls back per test.

**Rationale**:
- Constitution VII requires this exactly.
- `tmpfs` makes the test DB ephemeral and fast (no on-disk fsync), and guarantees no test data persists across runs.
- Separate port prevents an accidental connection to the live DB even if env vars are misconfigured.

**Alternatives considered**:
- SQLite for tests: rejected; the production DB is Postgres-specific (text search, possibly JSONB columns), and Constitution VII is explicit.

---

## R10. Backups for the live database

**Decision**: Add `prodrigestivill/postgres-backup-local` as the `db-backup` service in `docker-compose.yml`. Configuration: schedule `@daily`, keep 7 daily / 4 weekly / 6 monthly, bind-mount to `./backups/`. `backups/` added to `.gitignore`.

**Rationale**:
- Constitution VII mandates this configuration verbatim. The catalogue is the user's main asset, even if small.

**Alternatives considered**:
- Cron-on-host `pg_dump`: rejected; harder to manage retention, splits operational concerns across host and Compose. The dedicated backup container is the constitution's recommended pattern.

---

## R11. Logging configuration

**Decision**: A single `src/logging_config.py` configures the root logger to emit `%(asctime)s %(levelname)s %(name)s %(message)s` at INFO level by default (DEBUG when `DEBUG=true`). FastAPI startup imports and applies it once. External-call wrappers (`recognition.call_gemini`, `tmdb.search_movie`) log request shape and response status. All `try/except` blocks log with context before swallowing or re-raising.

**Rationale**:
- Constitution VI is uncompromising on this and explicitly forbids silent `except`.
- Request-shape logging on Gemini/TMDB calls makes a failed shop check diagnosable from the application log alone, without needing access to the multimodal request bodies.

**Alternatives considered**:
- Structured (JSON) logging: deferred; nice to have, but stdout text logs are sufficient for a single-user prototype and Coolify ships them out of the box.

---

## Open items deferred to implementation

These were noted but do not require resolution before Phase 1 design:

1. **Feasibility spike photos**: the spec calls for a 5-shelf spike before full build. The plan's first task in `tasks.md` will be that spike, and its results may force a revisit of R1 (model selection) or R2 (prompt design).
2. **Service-worker cache invalidation**: a basic version-string hash on the shell URLs is sufficient for v1; revisit if a deployment needs a hot reload of the JS modules.
3. **Catalogue review UX details**: the spec leaves the visual design open. The HTMX page layout will be drafted at template-writing time.
