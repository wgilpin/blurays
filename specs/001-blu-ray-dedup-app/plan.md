# Implementation Plan: Blu-ray / DVD Charity Shop Dedup App

**Branch**: `001-blu-ray-dedup-app` | **Date**: 2026-04-26 | **Spec**: [spec.md](./spec.md)
**Input**: Feature specification from `/specs/001-blu-ray-dedup-app/spec.md`

> [!WARNING]
> **DEPRECATION NOTICE**: The Python backend/FastAPI web application (in `src/`) is deprecated. Future edits and feature development should focus exclusively on the local Flutter application located in the `mobile/` directory.

## Summary

A single-user installable PWA that helps the user avoid duplicate DVD/Blu-ray purchases in charity shops. The user photographs shop shelves and gets a three-bucket result (owned-on-Blu-ray / owned-on-DVD / not-owned) with wanted-list hits highlighted. Recognition is server-side (Gemini 3 multimodal → TMDB canonicalisation → Postgres catalogue); matching runs client-side against an IndexedDB snapshot so it works offline in shops with poor signal. Catalogue maintenance is full re-seed via shelf photos, never incremental edits at scale.

## Technical Context

**Language/Version**: Python (latest stable supported by `uv`, expected 3.12+).
**Primary Dependencies**: FastAPI, Jinja2, HTMX, Pydantic v2, SQLAlchemy 2.x, Alembic, `google-genai` SDK (Gemini 3-series), `httpx` for TMDB, `pytest`, `ruff`, `mypy`.
**Storage**: PostgreSQL 16 in Docker (canonical catalogue + wanted list + Gemini/TMDB call audit). Browser-side IndexedDB for the offline catalogue snapshot.
**Testing**: `pytest` with mocked Gemini and TMDB boundaries (per Constitution I); separate Postgres test container on its own port with a `tmpfs` volume; `TEST_DATABASE_URL` configured in `pyproject.toml` `[tool.pytest.ini_options]`.
**Target Platform**: Android Chrome installed PWA for the client; Linux (Coolify-managed Docker) for the backend.
**Project Type**: Web application — single FastAPI service that renders HTMX views and serves PWA assets, talks to its own Postgres, and calls two external services (Gemini, TMDB).
**Performance Goals**: Shop check end-to-end ≤ 20s p95 (per spec SC-002, dominated by Gemini latency). Offline match against a <100-entry catalogue is effectively instant. Seed for <100 titles ≤ 15 minutes wall clock including review (SC-003).
**Constraints**: Matching MUST work fully offline (no network during shop check beyond the recognition request itself, which is the only step that needs signal — and once recognition results are in hand, classification proceeds against the local IndexedDB cache, so a flaky shop signal cannot derail the bucket display). Vision model is restricted to Gemini 3-series ONLY (Constitution); 2-series forbidden. Photos are NOT long-term persisted; only short-lived cache for retry/debug.
**Scale/Scope**: Single user, single device. ≤100 catalogue entries, ≤30 spines per shelf photo, low single-digit shop checks per week, low single-digit re-seeds per year. No multi-tenant, no auth beyond access to the user's own backend (which sits behind Cloudflare tunnel; assumed already gated at the infra layer).

## Constitution Check

*GATE: Must pass before Phase 0 research. Re-check after Phase 1 design.*

| Principle | Status | Notes |
| --------- | ------ | ----- |
| I. Test-First for Backend Logic (NON-NEGOTIABLE) | PASS | Matching, TMDB canonicalisation, catalogue mutation, and recognition-result parsing are all pure backend logic and will be developed test-first with mocked Gemini/TMDB. FastAPI endpoint handlers and Jinja templates are exempt per the principle. |
| II. Strong Typing, No `Any` | PASS | Pydantic v2 models for all wire payloads; SQLAlchemy 2.x typed mappings for ORM; mypy in strict mode for `src/` (configured in `pyproject.toml`). No `Any` anticipated; if it surfaces in third-party glue, it gets a justifying comment. |
| III. Functional Over Object-Oriented | PASS | Business logic lives in pure modules (`matching.py`, `recognition.py`, `tmdb.py`, `catalogue.py`). Classes only where the framework demands them: Pydantic models, SQLAlchemy mapped classes, FastAPI router objects, custom exception types. |
| IV. Simplicity Over Sophistication | PASS | One service, one database, one frontend. No plugin layer, no abstraction over Gemini for "future model swapping," no caching tier beyond the IndexedDB the spec requires. Endpoint surface is small and tracks the user stories 1:1. |
| V. Server-Rendered Frontend, Minimal JavaScript | PASS | Pages are Jinja+HTMX. JS is restricted to the three places the constitution explicitly permits: camera capture, IndexedDB cache management, offline matching. All JS lives in static `.js` files under `src/static/js/`; no inline `<script>` blocks. |
| VI. Comprehensive Observability | PASS | A single `logging` configuration in `src/logging_config.py`. Every external call (Gemini, TMDB) logs request shape and response status at INFO. Every caught exception logs with context at WARNING/ERROR. No bare `except`. |
| VII. Database Isolation and Backups | PASS | `docker-compose.yml` defines four services: `app` (FastAPI), `db` (Postgres, persistent volume), `db-test` (Postgres, `tmpfs`, separate port), `db-backup` (`prodrigestivill/postgres-backup-local`, daily, 7d/4w/6m retention, bind-mounted to `./backups/`). `backups/` listed in `.gitignore`. `TEST_DATABASE_URL` points at `db-test`. Any `docker compose` / `alembic` invocation will be confirmed with the user before execution. |

**Result**: All gates pass. No entries in Complexity Tracking.

## Project Structure

### Documentation (this feature)

```text
specs/001-blu-ray-dedup-app/
├── plan.md              # This file
├── spec.md              # Feature specification (already written)
├── research.md          # Phase 0 output
├── data-model.md        # Phase 1 output
├── quickstart.md        # Phase 1 output
├── contracts/
│   ├── http-api.md      # FastAPI endpoint contracts
│   └── client-storage.md # IndexedDB schema contract
├── checklists/
│   └── requirements.md  # Spec quality checklist (already written)
└── tasks.md             # Phase 2 output (created by /speckit-tasks)
```

### Source Code (repository root)

```text
src/
├── __init__.py
├── main.py                  # FastAPI app factory
├── logging_config.py        # Single logging setup (Constitution VI)
├── settings.py              # Pydantic Settings (env vars: DB URL, Gemini key, TMDB key)
├── db.py                    # SQLAlchemy engine + session dependency
├── models_db.py             # SQLAlchemy mapped classes (CatalogueEntry, WantedEntry, RecognitionAuditLog)
├── models_api.py            # Pydantic request/response models
├── matching.py              # Pure: recognised spines × catalogue → ShopCheckResult (server-side equivalent for tests)
├── recognition.py           # Gemini 3 multimodal call + structured-output parsing
├── tmdb.py                  # TMDB search + year disambiguation + edition collapsing
├── catalogue.py             # Catalogue read/replace/edit functions (pure where possible; thin DB wrapper otherwise)
├── api/
│   ├── __init__.py
│   ├── pages.py             # HTMX-rendered HTML routes (/, /catalogue, /wanted, /shop-check)
│   ├── recognise.py         # POST /api/recognise (multipart photo)
│   ├── catalogue.py         # Catalogue CRUD endpoints (sync, replace, edit)
│   └── wanted.py            # Wanted-list CRUD endpoints
├── templates/               # Jinja2 templates (no inline JS)
│   ├── base.html
│   ├── home.html
│   ├── catalogue.html
│   ├── wanted.html
│   └── shop_check.html
├── static/
│   ├── css/
│   │   └── app.css
│   ├── js/
│   │   ├── camera.js          # Camera/file-picker capture
│   │   ├── catalogue-cache.js # IndexedDB sync from server
│   │   ├── offline-match.js   # Client-side matching against IndexedDB
│   │   └── pwa-register.js    # Service worker registration
│   ├── pwa/
│   │   ├── manifest.webmanifest
│   │   ├── sw.js              # Service worker (cache shell + catalogue snapshot)
│   │   └── icons/             # Android install icons
│   └── img/

alembic/
├── env.py
└── versions/

tests/
├── conftest.py              # Pytest fixtures: test DB session, mocked Gemini, mocked TMDB
├── unit/
│   ├── test_matching.py
│   ├── test_recognition_parsing.py
│   ├── test_tmdb.py
│   └── test_catalogue.py
└── integration/
    ├── test_api_recognise.py
    ├── test_api_catalogue.py
    └── test_api_wanted.py

docker-compose.yml           # app, db, db-test, db-backup
Dockerfile
pyproject.toml               # uv-managed; ruff + mypy + pytest config; TEST_DATABASE_URL
.env.example
.gitignore                   # includes backups/
backups/                     # bind-mounted, gitignored
```

**Structure Decision**: Single FastAPI service with co-located server-rendered templates and PWA static assets. Justification: the constitution mandates one container per concern (so app and DB are separate containers) but does not require splitting the application code itself into separate frontend/backend repos. The frontend IS HTMX-rendered server templates plus a small PWA shim — there is no SPA to host separately. The `src/api/` split between `pages.py` (HTML routes) and per-resource API routers (`recognise.py`, `catalogue.py`, `wanted.py`) keeps the HTMX surface and the JSON API surface visually separated within a single Python package.

## Complexity Tracking

> **Fill ONLY if Constitution Check has violations that must be justified**

No violations. Section intentionally empty.
