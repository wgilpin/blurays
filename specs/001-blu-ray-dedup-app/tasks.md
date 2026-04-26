---

description: "Task list for Blu-ray / DVD Charity Shop Dedup App"
---

# Tasks: Blu-ray / DVD Charity Shop Dedup App

**Input**: Design documents in [/Users/will/projects/blurays/specs/001-blu-ray-dedup-app/](.)
**Prerequisites**: [plan.md](./plan.md), [spec.md](./spec.md), [research.md](./research.md), [data-model.md](./data-model.md), [contracts/http-api.md](./contracts/http-api.md), [contracts/client-storage.md](./contracts/client-storage.md)

**Tests**: Test tasks ARE included for backend-logic modules and API endpoints. This is required by Constitution principle I ("Test-First for Backend Logic — NON-NEGOTIABLE"). Tests are NOT included for Jinja templates and pure HTML routes (explicitly exempt by the same principle).

**Organization**: Tasks are grouped by user story to enable independent implementation and testing of each story.

## Format: `[ID] [P?] [Story] Description`

- **[P]**: Can run in parallel (different files, no dependencies on incomplete tasks)
- **[Story]**: Which user story this task belongs to (US1, US2, US3)
- All file paths are absolute, anchored at `/Users/will/projects/blurays/`

## Path Conventions

Single Python project per [plan.md](./plan.md): `src/` and `tests/` at the repository root, with PWA assets under `src/static/` and templates under `src/templates/`.

---

## Phase 1: Setup (Shared Infrastructure)

**Purpose**: Project scaffolding, dependency management, container layout. No business logic yet.

- [ ] T001 Create directory tree per plan.md "Project Structure" — empty `src/`, `src/api/`, `src/templates/`, `src/static/{css,js,pwa/icons,img}/`, `alembic/versions/`, `tests/{unit,integration}/`, `scripts/`, `backups/` at repo root.
- [ ] T002 Initialize `uv` project with `pyproject.toml` listing runtime deps (`fastapi`, `uvicorn[standard]`, `jinja2`, `python-multipart`, `pydantic`, `pydantic-settings`, `sqlalchemy[asyncio]`, `psycopg[binary]`, `alembic`, `google-genai`, `httpx`) and dev deps (`pytest`, `pytest-asyncio`, `ruff`, `mypy`).
- [ ] T003 [P] Configure `ruff` and `mypy` (strict) in `pyproject.toml`; add `[tool.mypy]` block excluding `alembic/versions/` and `[tool.ruff]` block with sensible line-length / rules.
- [ ] T004 [P] Configure `pytest` in `pyproject.toml` `[tool.pytest.ini_options]` with `env = ["TEST_DATABASE_URL=postgresql+psycopg://test:test@localhost:55433/blurays_test"]` and `testpaths = ["tests"]`.
- [ ] T005 [P] Create `.env.example` listing `DATABASE_URL`, `TEST_DATABASE_URL`, `GEMINI_API_KEY`, `TMDB_API_KEY`, `DEBUG`. Create `.gitignore` adding `.env`, `backups/`, `__pycache__/`, `.venv/`, `tmp/`.
- [ ] T006 Create `docker-compose.yml` defining four services per Constitution VII and research §§R9–R10: `app` (build from local Dockerfile), `db` (postgres:16, persistent volume), `db-test` (postgres:16, host port 55433, `tmpfs` volume), `db-backup` (`prodrigestivill/postgres-backup-local`, `@daily`, retention 7d/4w/6m, bind-mount `./backups/`).
- [ ] T007 [P] Create `Dockerfile` for the FastAPI app (uv-based multi-stage build: install deps, copy `src/` and `alembic/`, run `uvicorn src.main:app`).

**Checkpoint**: Repo skeleton exists, `uv sync` works, `ruff` and `mypy` pass on the (still-empty) `src/`. No containers started yet — all `docker compose` commands wait for explicit user approval (Constitution VII).

---

## Phase 2: Foundational (Blocking Prerequisites)

**Purpose**: Shared infrastructure that every user story depends on: settings, logging, DB layer, base templates/PWA shell, shared external clients (Gemini + TMDB), and the feasibility spike that gates the wider build.

**⚠️ CRITICAL**: No user story work can begin until this phase is complete.

### Backend foundation

- [ ] T008 [P] Implement `src/settings.py` using `pydantic-settings`: typed fields `database_url`, `gemini_api_key`, `tmdb_api_key`, `debug`. No `Any`. Loaded once via `lru_cache`-d `get_settings()`.
- [ ] T009 [P] Implement `src/logging_config.py` per research §R11: configures the root logger with `%(asctime)s %(levelname)s %(name)s %(message)s` format, INFO by default, DEBUG when `settings.debug`. Exports `configure_logging()` called once from `main.py`.
- [ ] T010 [P] Implement `src/db.py`: SQLAlchemy `engine` and `SessionLocal` factory bound to `settings.database_url`, plus a FastAPI `Depends`-able `get_session` generator. Use SQLAlchemy 2.x typed `MappedAsDataclass` style (no untyped `dict`s).
- [ ] T011 Implement `src/models_db.py`: SQLAlchemy mapped classes `CatalogueEntry`, `WantedEntry`, `RecognitionAuditLog` matching [data-model.md](./data-model.md) exactly — all fields typed, `CHECK` and `UNIQUE` constraints declared, no `Any`.
- [ ] T012 Configure Alembic (`alembic init alembic`, edit `alembic/env.py` to import `Base.metadata` from `src/models_db.py` and read URL from `settings.database_url`); generate revision `0001_initial.py` creating the three tables with the constraints from data-model.md. Migration MUST be reviewed (do not auto-`alembic upgrade head` without user approval per Constitution VII).
- [ ] T013 Implement `src/main.py`: FastAPI app factory `create_app()` that calls `configure_logging()`, mounts `/static`, registers `Jinja2Templates`, and includes routers (placeholders for now — populated by per-story tasks). Module-level `app = create_app()` for uvicorn.

### Frontend foundation

- [ ] T014 [P] Create `src/templates/base.html` — minimal HTMX-aware shell: `<html>` with `<head>` linking `app.css`, `manifest.webmanifest`, and the PWA registration script; HTMX from CDN; `{% block content %}{% endblock %}`. NO inline `<script>` (Constitution V).
- [ ] T015 [P] Create `src/static/css/app.css` — minimal: typography reset, three bucket colours (owned-bluray = blue, owned-dvd = grey, not-owned = green), wanted highlight (gold/yellow border), responsive on Android viewport.
- [ ] T016 [P] Create `src/static/pwa/manifest.webmanifest` per research §R6: `name`, `short_name`, `start_url=/`, `display=standalone`, `theme_color`, `background_color`, two `icons` entries (192px and 512px, `purpose="any maskable"`). Add placeholder PNG icons under `src/static/pwa/icons/` (real icons can replace later).
- [ ] T017 [P] Create `src/static/pwa/sw.js` per research §R6: pre-caches `/`, `/static/css/app.css`, `/static/js/*.js`; serves `/api/catalogue/snapshot` with stale-while-revalidate. Hand-written, ~50 lines, no Workbox.
- [ ] T018 [P] Create `src/static/js/pwa-register.js` — registers `/static/pwa/sw.js` on `DOMContentLoaded` if `'serviceWorker' in navigator`. Logs failures to `console.error`.
- [ ] T019 [P] Create `src/static/js/catalogue-cache.js` per [contracts/client-storage.md](./contracts/client-storage.md): exports `openDb()`, `syncSnapshot()`, `readSnapshotMeta()`. Implements composite key `${tmdb_id}:${format}` for `catalogue_snapshot`. Single transaction for replace.

### Test infrastructure

- [ ] T020 Create `tests/conftest.py` with fixtures: `db_session` (binds to `TEST_DATABASE_URL`, runs `Base.metadata.create_all` once per session, rolls back per test), `mock_gemini` (monkeypatches `src.recognition.call_gemini`), `mock_tmdb` (monkeypatches `src.tmdb.search_movie`), `client` (FastAPI `TestClient` with overridden `get_session`).

### Shared external-service clients (test-first per Constitution I)

- [ ] T021 [P] Write failing test `tests/unit/test_tmdb.py` covering: successful exact-title match, year-pinned match, Levenshtein-2 fuzzy match acceptance, fuzzy match rejection beyond threshold, no-match returns `None`, transport error raises a typed `TmdbError` (not bare `Exception`). All TMDB HTTP calls mocked at `httpx.AsyncClient.get`.
- [ ] T022 Implement `src/tmdb.py` — async `search_movie(query: str, year: int | None) -> CanonicalFilm | None` using `httpx`, returns a `CanonicalFilm` Pydantic model `{tmdb_id, canonical_title, release_year}`. Logs request/response per Constitution VI. Make T021 pass.
- [ ] T023 [P] Write failing test `tests/unit/test_recognition_parsing.py` covering: well-formed Gemini response → list of `RecognisedSpine`; malformed response → typed `RecognitionParseError`; empty response → empty list; low-confidence spine retains `confidence='low'`; `format="Blu-ray"` → `format_guess="bluray"`, `format="DVD"` → `format_guess="dvd"`, `format="unknown"` → `format_guess=None`; year preserved when present, `None` when absent; compilation-pack title (`"A / B / C"`) returned as-is for downstream handling. Mock the Gemini SDK boundary (`google.genai.Client.models.generate_content`).
- [ ] T024 Implement `src/recognition.py` — port the proven prompt + JSON `response_schema` + `thinking_config(thinking_budget=512)` + `media_resolution="MEDIA_RESOLUTION_HIGH"` from [spike/test_recognition.py](../../spike/test_recognition.py). Define `RecognisedSpine` Pydantic model with `format_guess: Literal["bluray","dvd"] | None` (post-mapped from Gemini's `"Blu-ray"|"DVD"|"unknown"`). Async `call_gemini(image_bytes: bytes, model_name: str) -> list[RecognisedSpine]`. Logs photo size, model name, status, spine count, and `usage_metadata` token counts per Constitution VI. Make T023 pass.

### Feasibility spike (already complete)

- [x] T025 Spike script exists at [spike/test_recognition.py](../../spike/test_recognition.py) — no work required. (Originally planned as `scripts/spike_recognition.py`; kept under `spike/` since that's where the user wrote it and where the result JSONs live.)
- [x] T026 Spike has been run against four real home-shelf photos (`spike/PXL_*.jpg`) with results in `spike/PXL_*.result.json`: titles read accurately with qualifiers preserved, formats correctly tagged, no confident hallucinations, latency ~5s/image. Pass criteria from [spike/README.md](../../spike/README.md) met.

**Checkpoint**: Foundation ready. Database schema migrates cleanly against `db-test`; both external-service modules pass their tests with mocked transports; the spike has already validated that Gemini 3 Flash produces usable output on real photos. User story implementation can now begin.

---

## Phase 3: User Story 1 - Check a charity shop shelf for duplicates (Priority: P1) 🎯 MVP

**Goal**: User photographs a shop shelf, gets a three-bucket result (owned Blu-ray / owned DVD / not owned) with unrecognised spines surfaced separately. Matching works offline once the catalogue snapshot has been synced. Conservative on ownership claims (FR-007, SC-005).

**Independent Test**: Manually insert a small set of `catalogue_entries` rows in the live DB. Open `/shop-check`, upload a test photo, verify the three buckets render correctly and that unrecognised spines appear in their own group with no false ownership claims.

### Tests for User Story 1

- [ ] T027 [P] [US1] Write failing test `tests/unit/test_matching.py` covering `bucket_spines(spines, catalogue, wanted)`: spine-with-tmdb-id matching catalogue Blu-ray → `owned_bluray`; matching DVD-only → `owned_dvd`; no match → `not_owned`; `tmdb_id=None` → `unrecognised`; spine on wanted list AND not owned → `wanted=true`; spine on wanted list AND owned → `wanted=false` (owned wins per spec edge case).
- [ ] T028 [P] [US1] Write failing integration test `tests/integration/test_api_recognise.py` — `POST /api/recognise` with multipart photo, mocked Gemini returning 3 spines and mocked TMDB canonicalising 2 of them: response shape matches [contracts/http-api.md](./contracts/http-api.md), audit log row written, returns 502 on Gemini error, returns 400 on missing photo.
- [ ] T029 [P] [US1] Write failing integration test `tests/integration/test_api_catalogue_snapshot.py` — `GET /api/catalogue/snapshot` returns version + entries + wanted, ETag header matches `version`, `If-None-Match` returns 304.

### Implementation for User Story 1

- [ ] T030 [P] [US1] Implement `src/matching.py` — pure function `bucket_spines(spines: list[RecognisedSpine], catalogue: list[CatalogueEntry], wanted: list[WantedEntry]) -> ShopCheckResult`. Matches contracts/client-storage.md `bucketSpines()` semantics so server and client stay equivalent. Make T027 pass.
- [ ] T031 [P] [US1] Implement `src/models_api.py` — Pydantic v2 request/response models for `/api/recognise` (`RecogniseRequest`, `RecogniseResponse`, `RecognisedSpineOut`, `UnrecognisedItem`) and `/api/catalogue/snapshot` (`CatalogueSnapshot`, `CatalogueSnapshotEntry`, `WantedSnapshotEntry`).
- [ ] T032 [US1] Implement `src/api/recognise.py` — `POST /api/recognise` router. Streams uploaded photo to `recognition.call_gemini`, canonicalises each high/medium-confidence spine via `tmdb.search_movie`, writes a `RecognitionAuditLog` row, returns `RecogniseResponse`. Catches Gemini errors (one auto-retry per spec assumption), returns 502 if both attempts fail. Logs at INFO per Constitution VI. Make T028 pass.
- [ ] T033 [US1] Implement `src/api/catalogue.py` — `GET /api/catalogue/snapshot` router (only the read-side for now; write-side endpoints come in US2). Computes `version` as `v1-{generated_at}-{hash(entries+wanted)}`, returns wanted as empty list until US3 populates the table. Sends `ETag` header; honours `If-None-Match` with 304. Make T029 pass.
- [ ] T034 [US1] Wire routers from T032 and T033 into `src/main.py`'s `create_app()`.
- [ ] T035 [P] [US1] Implement `src/static/js/offline-match.js` per [contracts/client-storage.md](./contracts/client-storage.md) — exports `bucketSpines(recognisedResponse)`, opens read-only IndexedDB transaction, returns `ShopCheckResult` with `wanted` flag set per the same logic as `src/matching.py`.
- [ ] T036 [P] [US1] Implement `src/static/js/camera.js` — exposes a hidden `<input type="file" accept="image/*" capture="environment">` for camera capture and a separate file picker for library selection (FR-001). Downscales to max 2048px on long edge (canvas + `toBlob` JPEG quality 0.85 per research §R7), then `fetch('/api/recognise', { method: 'POST', body: formData })`.
- [ ] T037 [US1] Create `src/templates/shop_check.html` — extends base, renders camera button + file picker (HTMX form), result container with four sections (owned Blu-ray, owned DVD, not owned, unrecognised). On `/api/recognise` response, calls `bucketSpines()` from offline-match.js then renders into the result container. Wanted-flag highlight rule already in place even though wanted store is empty until US3.
- [ ] T038 [US1] Add `GET /shop-check` route to `src/api/pages.py` rendering `shop_check.html`. Add `GET /` route rendering `home.html` (minimal landing — links to /shop-check, /catalogue, /wanted). Wire `pages` router into `create_app()`.

**Checkpoint**: With a manually-seeded catalogue, the user can open `/shop-check` on Android Chrome, photograph a shelf, and receive a correctly-bucketed result. Offline matching works once a snapshot has synced. MVP is shippable.

---

## Phase 4: User Story 2 - Seed and re-seed the personal catalogue from home shelf photos (Priority: P2)

**Goal**: User photographs home shelves, reviews the recognised entries, commits them as the catalogue. Re-seeding atomically replaces the existing catalogue. Designed to take <15 minutes for <100 titles (SC-003).

**Independent Test**: Photograph a small home shelf (or use 2–3 spike photos), open `/catalogue/seed`, run recognition, edit/correct/remove entries in the review form, click "Replace catalogue". Verify the catalogue is replaced atomically and the IndexedDB snapshot picks up the change on the next page load.

### Tests for User Story 2

- [ ] T039 [P] [US2] Write failing test `tests/unit/test_catalogue.py` covering `replace_catalogue(session, entries)`: atomic replace (DELETE all + INSERT new in a single transaction), rejects duplicate `(tmdb_id, format)` pairs in the input, leaves prior catalogue intact on validation error, raises typed `CatalogueValidationError` for bad inputs.
- [ ] T040 [P] [US2] Write failing integration test `tests/integration/test_api_catalogue.py` for the write-side endpoints: `POST /api/catalogue/replace` (200 happy path + 400 duplicate), `POST /api/catalogue/entry` (201 + 409 on duplicate), `PATCH /api/catalogue/entry/{id}` (200 format change), `DELETE /api/catalogue/entry/{id}` (204).

### Implementation for User Story 2

- [ ] T041 [P] [US2] Implement `src/catalogue.py` — pure functions `read_catalogue(session)`, `replace_catalogue(session, entries)`, `add_entry(session, ...)`, `update_entry_format(session, entry_id, format)`, `delete_entry(session, entry_id)`. Each calls `tmdb.search_movie` where canonical title/year are needed, logs at INFO. Make T039 pass.
- [ ] T042 [P] [US2] Extend `src/models_api.py` with catalogue write-side models (`CatalogueReplaceRequest`, `CatalogueReplaceResponse`, `CatalogueEntryCreate`, `CatalogueEntryPatch`, `CatalogueEntryOut`).
- [ ] T043 [US2] Extend `src/api/catalogue.py` with write-side endpoints: `POST /api/catalogue/replace`, `POST /api/catalogue/entry`, `PATCH /api/catalogue/entry/{id}`, `DELETE /api/catalogue/entry/{id}`. Each delegates to `src/catalogue.py`. Make T040 pass.
- [ ] T044 [US2] Create `src/templates/catalogue.html` — extends base, lists current catalogue rows in a table, each row HTMX-editable (format dropdown) and HTMX-deletable. Header includes a "Sync now" button that triggers `catalogue-cache.js` `syncSnapshot()`.
- [ ] T045 [US2] Create `src/templates/catalogue_seed.html` — multi-photo upload form (each photo posts to `/api/recognise` with `purpose=seed`), aggregates recognised spines into a reviewable table (each row a checkbox + format dropdown), submit button posts the curated list to `/api/catalogue/replace`.
- [ ] T046 [US2] Add HTMX fragment routes to `src/api/pages.py`: `POST /catalogue/edit/{entry_id}` (returns updated `<tr>` fragment), `DELETE /catalogue/edit/{entry_id}` (returns empty 200 + `HX-Trigger: catalogue-changed`). Add page routes `GET /catalogue` and `GET /catalogue/seed`.

**Checkpoint**: User can seed the catalogue from photos and re-seed at will. MVP + catalogue self-service in place.

---

## Phase 5: User Story 3 - Maintain a wanted list and have it surface in shop checks (Priority: P3)

**Goal**: User maintains a small wanted list. When a wanted film appears on a shelf during a shop check, it is visually distinct in the result. Wanted matching is format-agnostic (FR-019). Owned beats Wanted in display (per spec edge case).

**Independent Test**: Open `/wanted`, add 2–3 priority films via the TMDB picker. Run a shop check on a shelf containing one of them. Verify the wanted film is visually highlighted distinctly from other "not owned" entries.

### Tests for User Story 3

- [ ] T047 [P] [US3] Write failing integration test `tests/integration/test_api_wanted.py` covering: `GET /api/wanted` (200 with list), `POST /api/wanted` (201 + canonical title fetched + 409 on duplicate), `DELETE /api/wanted/{id}` (204), `GET /api/tmdb/search?q=...` (200 with capped 10 results, 200 with empty list when no results).

### Implementation for User Story 3

- [ ] T048 [P] [US3] Extend `src/models_api.py` with wanted models (`WantedEntryCreate`, `WantedEntryOut`, `TmdbSearchResult`).
- [ ] T049 [US3] Implement `src/api/wanted.py` — `GET /api/wanted`, `POST /api/wanted` (calls `tmdb.search_movie` to populate canonical fields), `DELETE /api/wanted/{id}`, `GET /api/tmdb/search` (proxies TMDB search, capped at 10 results, hides API key from client). Make T047 pass.
- [ ] T050 [US3] Wire wanted router into `src/main.py`. Update `src/api/catalogue.py` `GET /api/catalogue/snapshot` to populate `wanted` from the `wanted_entries` table (was empty list in T033).
- [ ] T051 [US3] Create `src/templates/wanted.html` — extends base, lists wanted entries (each row HTMX-deletable), add form with a debounced HTMX live picker calling `GET /tmdb/search` and rendering options as a fragment.
- [ ] T052 [US3] Add HTMX fragment routes to `src/api/pages.py`: `POST /wanted/add` (returns new `<tr>` fragment + `HX-Trigger: wanted-changed`), `DELETE /wanted/{id}` (returns empty 200 + `HX-Trigger`), `GET /tmdb/search` (returns option-list fragment for the live picker). Add page route `GET /wanted`.
- [ ] T053 [US3] Verify (no code change required) that `src/static/js/offline-match.js` and `src/templates/shop_check.html` already render the wanted highlight when the snapshot contains wanted entries — both were built wanted-aware in US1 (T035, T037).

**Checkpoint**: All three user stories fully functional. The PWA delivers the entire v1 feature set.

---

## Phase 6: Polish & Cross-Cutting Concerns

**Purpose**: Final passes that span stories.

- [ ] T054 [P] Self-audit `src/` for bare `except` blocks and unlogged exception handlers. Fix every instance per Constitution VI. Add a `# justified: <reason>` comment if a bare-`except`-equivalent is genuinely the right call.
- [ ] T055 [P] Self-audit `src/` for `typing.Any` and untyped `dict[...]` parameters/returns. Replace each with a proper type or add a justifying comment per Constitution II.
- [ ] T056 [P] Self-audit `src/templates/` for inline `<script>` blocks. Move any to `src/static/js/` per Constitution V.
- [ ] T057 Run the full quickstart.md "First-time setup" flow on a clean checkout (`uv sync`, `cp .env.example .env`, fill keys, ASK before `docker compose up -d`, ASK before `alembic upgrade head`, start uvicorn). Confirm the home page renders.
- [ ] T058 Run `uv run pytest`, `uv run ruff check src/ tests/`, `uv run mypy src/`. Fix every failure (Constitution Development Workflow: pre-existing failures cannot be left unaddressed).
- [ ] T059 Manually validate each user story's "Independent Test" criterion from spec.md against the running app on a real Android device installed as a PWA.

---

## Dependencies & Execution Order

### Phase Dependencies

- **Setup (Phase 1)**: No dependencies — start immediately.
- **Foundational (Phase 2)**: Depends on Setup. The feasibility spike (T026) is the gate — if it fails, halt and revisit research §§R1–R2 before continuing.
- **User Story 1 (Phase 3)**: Depends on Foundational. This is the MVP.
- **User Story 2 (Phase 4)**: Depends on Foundational. Independent of US1 (US1 can be tested with manual DB inserts; US2 brings in the photo-seed UX).
- **User Story 3 (Phase 5)**: Depends on Foundational. Independent of US1 and US2 (snapshot already wanted-aware, offline-match already wanted-aware — US3 only adds the way to populate wanted).
- **Polish (Phase 6)**: Depends on whichever stories you've shipped.

### Within Each Phase

- All test tasks for backend logic MUST be written and FAIL before the corresponding implementation task (Constitution I).
- Models before services that use them; services before endpoints that call them; endpoints before templates that hit them.
- Within a story, the recommended order is: tests → pure logic → API endpoint → frontend JS → template + page route.

### Parallel Opportunities

- **Setup**: T003, T004, T005, T007 in parallel after T001/T002.
- **Foundational backend**: T008, T009, T010 in parallel; T011 depends on T010; T014–T019 (frontend foundation) all in parallel and independent of backend foundation.
- **Foundational tests**: T021 and T023 in parallel (different files, different mocks).
- **Within US1**: T027, T028, T029 (tests) all in parallel; T030, T031, T035, T036 (implementation across separate files) all in parallel after their tests.
- **Within US2**: T039 + T040 in parallel; T041 + T042 in parallel.
- **Polish**: T054, T055, T056 in parallel.

---

## Parallel Example: User Story 1

```bash
# After Foundational is complete, launch the three US1 tests in parallel:
Task: "Write failing test tests/unit/test_matching.py"
Task: "Write failing integration test tests/integration/test_api_recognise.py"
Task: "Write failing integration test tests/integration/test_api_catalogue_snapshot.py"

# Once tests are red, launch independent implementation tasks in parallel:
Task: "Implement src/matching.py"
Task: "Implement src/models_api.py"
Task: "Implement src/static/js/offline-match.js"
Task: "Implement src/static/js/camera.js"
```

---

## Implementation Strategy

### MVP First (User Story 1 only)

1. Phase 1 (Setup) → 2 (Foundational, including the spike gate at T026).
2. Phase 3 (US1).
3. **STOP and validate**: manually seed a catalogue, run a shop check, confirm the three buckets render correctly. Install on Android.
4. Ship as MVP.

### Incremental Delivery

Each subsequent story is a clean increment:

1. MVP shipped → User has a working dedup tool with manual catalogue seeding.
2. + US2 (Phase 4) → User can self-serve catalogue seeding via photos.
3. + US3 (Phase 5) → User gets wanted-list highlights.
4. Polish (Phase 6) → Audit and validation pass.

### Notes

- `[P]` tasks = different files, no dependencies on incomplete tasks.
- `[Story]` label maps each US task back to spec.md user stories for traceability.
- Verify failing tests before implementing (Constitution I).
- Commit after each task or logical group (the `after_*` git hooks are optional and surface a `/speckit-git-commit` prompt).
- Any `docker compose`, `alembic`, or other infrastructure command MUST be confirmed with the user before execution (Constitution VII).
- Pre-existing test failures cannot be left unaddressed (Constitution Development Workflow).
