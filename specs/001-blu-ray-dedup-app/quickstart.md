# Quickstart: Blu-ray / DVD Charity Shop Dedup App

Local development on macOS / Linux. Production deployment is via Coolify (Docker Compose) and is out of scope for this guide.

---

## Prerequisites

- `uv` (Python package manager) — install per https://docs.astral.sh/uv/.
- Docker + Docker Compose (Compose v2 syntax).
- A Google AI Studio API key with Gemini 3-series access.
- A TMDB API key (free; v3 auth).

---

## First-time setup

1. Clone the repo and `cd` into it.
2. Install Python dependencies:

   ```sh
   uv sync
   ```

3. Copy the env template:

   ```sh
   cp .env.example .env
   ```

   Fill in:
   - `DATABASE_URL=postgresql+psycopg://blurays:blurays@localhost:5432/blurays`
   - `TEST_DATABASE_URL=postgresql+psycopg://test:test@localhost:55433/blurays_test`
   - `GEMINI_API_KEY=...`
   - `TMDB_API_KEY=...`
   - `DEBUG=true` (enables short-lived photo cache for the feasibility spike)

4. Bring up the databases (live + test + backup container) — **ASK BEFORE RUNNING**, per Constitution VII:

   ```sh
   docker compose up -d db db-test db-backup
   ```

5. Apply migrations to the live DB — **ASK BEFORE RUNNING**:

   ```sh
   uv run alembic upgrade head
   ```

6. Run the FastAPI dev server:

   ```sh
   uv run uvicorn src.main:app --reload --host 0.0.0.0 --port 8000
   ```

7. Open `http://localhost:8000/` in Chrome.

---

## Running the test suite

```sh
uv run pytest
```

The `pytest` config in `pyproject.toml` exports `TEST_DATABASE_URL`, so tests bind to the `db-test` container automatically. Tests mock both `recognition.call_gemini` and `tmdb.search_movie` at the module boundary (Constitution I) — no live API calls are made from tests.

To run a single layer:

```sh
uv run pytest tests/unit/test_matching.py
uv run pytest tests/integration/
```

---

## Linting and type checking

Both must pass before any save (Constitution Development Workflow):

```sh
uv run ruff check src/ tests/
uv run mypy src/
```

---

## Feasibility spike (already complete)

Per spec §"Ready for /specify?" and research §R1, a feasibility spike validated Gemini 3 Flash spine OCR before the wider build was committed to. The spike lives at [spike/test_recognition.py](../../spike/test_recognition.py) and has already been run against four real home-shelf photos (`spike/PXL_*.jpg`); the structured outputs are saved alongside as `spike/PXL_*.result.json` and pass the criteria documented in [spike/README.md](../../spike/README.md).

To re-run the spike (e.g. when iterating on the prompt):

```sh
cd spike
uv sync
export GEMINI_API_KEY=...
uv run python test_recognition.py PXL_*.jpg
```

The proven prompt and JSON response schema in `spike/test_recognition.py` are the source of truth for the production `src/recognition.py` module — copy them verbatim and only change them by deliberate prompt revision.

---

## Installing as a PWA on Android

1. Deploy to a public origin (Coolify + Cloudflare tunnel) — local `localhost` cannot install on a phone.
2. Open the deployed origin in Chrome on Android.
3. Tap the install prompt (or Chrome menu → "Install app").
4. The app appears in the Android launcher and runs in `display: standalone` mode.

The first launch performs an initial catalogue snapshot sync over the network. Subsequent launches work offline (matching against the IndexedDB snapshot); only the recognition step requires connectivity.

---

## Common operations

### Re-seed the catalogue

1. Open `/catalogue/seed`.
2. Photograph each home shelf in turn (multiple photos accepted).
3. Review the recognised list, correct/remove entries.
4. Click "Replace catalogue". The previous catalogue is atomically replaced.
5. The IndexedDB snapshot syncs automatically on the next page load.

### Run a shop check

1. (At home, with signal) ensure the catalogue snapshot is synced.
2. (In shop) open `/shop-check`.
3. Photograph the shelf.
4. Wait for the recognition response; the three-bucket result renders within ~20s.

### Add a wanted film

1. Open `/wanted`.
2. Type a title; the live TMDB picker shows candidates.
3. Click the right one. It joins the wanted list and shows up highlighted in future shop checks.

---

## Troubleshooting

| Symptom | Likely cause | Fix |
| ------- | ------------ | --- |
| `/api/recognise` returns 502 | Gemini API down or rate-limited | Check application log; the raw Gemini status is logged. Retry, or wait. |
| Shop check shows empty buckets | IndexedDB snapshot empty | Open `/catalogue` to trigger a sync; check `meta.snapshot_synced_at` in DevTools. |
| Tests fail with "could not connect to test DB" | `db-test` container not running | `docker compose up -d db-test` (after asking the user). |
| `mypy` complains about `google-genai` types | Third-party stub gap | Add a narrow `# type: ignore[<rule>]` with a one-line reason; do NOT introduce `Any`. |

---

## Where things live

| Concern | Path |
| ------- | ---- |
| FastAPI app factory | `src/main.py` |
| HTML routes | `src/api/pages.py` |
| JSON API routers | `src/api/recognise.py`, `src/api/catalogue.py`, `src/api/wanted.py` |
| Pure business logic | `src/matching.py`, `src/recognition.py`, `src/tmdb.py`, `src/catalogue.py` |
| ORM models | `src/models_db.py` |
| Wire models | `src/models_api.py` |
| Templates | `src/templates/` |
| Frontend JS | `src/static/js/` (camera, catalogue-cache, offline-match, pwa-register) |
| PWA manifest + service worker | `src/static/pwa/` |
| Migrations | `alembic/versions/` |
| Tests | `tests/unit/`, `tests/integration/` |
| Compose stack | `docker-compose.yml` (services: app, db, db-test, db-backup) |
