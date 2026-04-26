<!--
SYNC IMPACT REPORT
==================
Version change: (template) → 1.0.0
Bump rationale: Initial ratification — placeholders replaced with concrete
principles supplied by the project owner.

Modified principles:
  - [PRINCIPLE_1_NAME] → I. Test-First for Backend Logic (NON-NEGOTIABLE)
  - [PRINCIPLE_2_NAME] → II. Strong Typing, No `Any`
  - [PRINCIPLE_3_NAME] → III. Functional Over Object-Oriented
  - [PRINCIPLE_4_NAME] → IV. Simplicity Over Sophistication (Prototype Discipline)
  - [PRINCIPLE_5_NAME] → V. Server-Rendered Frontend, Minimal JavaScript
  (added) VI. Comprehensive Observability
  (added) VII. Database Isolation and Backups

Added sections:
  - Technology Standards (replaces [SECTION_2_NAME])
  - Development Workflow (replaces [SECTION_3_NAME])

Removed sections: none.

Templates requiring updates:
  - .specify/templates/plan-template.md  ✅ no change needed — Constitution
    Check section uses a "[Gates determined based on constitution file]"
    placeholder that defers correctly to this document at plan time.
  - .specify/templates/spec-template.md  ✅ no change needed — spec focuses on
    WHAT, not HOW; constitution governs implementation.
  - .specify/templates/tasks-template.md ✅ no change needed — "tests OPTIONAL"
    wording is compatible with the constitution's nuanced rule (tests-first
    for backend logic, none for endpoints/frontend); the planning agent
    resolves which applies per task.

Follow-up TODOs: none — all placeholders resolved.
-->

# Blu-ray Dedup App Constitution

## Core Principles

### I. Test-First for Backend Logic (NON-NEGOTIABLE)

Backend services and business-logic code MUST be developed test-first: write the
failing test, get user approval on the test, watch it fail, then implement.
Frontend components (HTMX templates, static assets) and FastAPI endpoint
handlers are EXEMPT from unit tests — endpoints are exercised through
higher-level integration paths and templates are validated by use.

Tests MUST NEVER call remote APIs (LLM providers, TMDB, any third-party HTTP
service). Mock at the boundary. A test whose only meaningful behaviour is
"does the remote API still work?" SHOULD NOT be written — it is a monitoring
concern, not a unit-test concern.

**Rationale**: The product's core risk is correctness of matching/ownership
logic, which is pure and easy to test. Endpoint and template testing is
low-leverage at prototype stage. Remote-API tests are flaky, slow, and waste
quota on every CI run while telling us nothing the production code path
won't.

### II. Strong Typing, No `Any`

Every function argument and return type MUST be expressed with Pydantic models,
`TypedDict`, dataclasses, or built-in primitives — never bare `dict`s for
structured data. `typing.Any` MUST be avoided; if it appears, the author MUST
justify it in a comment or refactor it away.

Code MUST pass `mypy` (strict where feasible) and `ruff` before being saved or
committed.

**Rationale**: Strong types catch a large class of LLM-pipeline bugs at
authoring time (wrong key on an OCR result, missing field on a TMDB match).
A prototype is the cheapest place to enforce this; retrofitting types later
is the expensive option.

### III. Functional Over Object-Oriented

Prefer pure functions, modules, and composition. Classes are reserved for
cases where the language or framework requires them: Pydantic models,
dataclasses, FastAPI routers/dependencies, exception types. Business logic
MUST NOT live in inheritance hierarchies or stateful service objects.

**Rationale**: The pipeline (photo → OCR → match → buckets) is naturally a
sequence of pure transformations. Functions compose, classes accumulate
state and ceremony.

### IV. Simplicity Over Sophistication (Prototype Discipline)

This codebase is a personal demo/prototype, not a production system. Apply
YAGNI ruthlessly:

- No abstractions for hypothetical future requirements.
- No feature flags, plugin systems, or configurability that nothing currently
  needs.
- Three similar lines beats a premature helper.

New features MUST NOT be added without explicit confirmation from the user.
"While I was here I also added X" is a constitution violation.

**Rationale**: The user has stated this is a demo. Scope creep on a personal
project is the dominant failure mode.

### V. Server-Rendered Frontend, Minimal JavaScript

The frontend is FastAPI-rendered HTML enhanced with HTMX. JavaScript is
permitted only when HTMX cannot achieve the required behaviour (e.g. camera
access, IndexedDB cache for offline matching). Any JavaScript MUST live in a
static `.js` file — NEVER inline in templates.

**Rationale**: Inline JS is impossible to lint, cache, or audit. HTMX covers
~95% of interactivity needs at a fraction of the complexity of a SPA, which
matches the prototype scope.

### VI. Comprehensive Observability

All exception handlers MUST log with context before swallowing or re-raising.
Silent `except` blocks are FORBIDDEN. Logging MUST use Python's `logging`
module (or a thin wrapper) with appropriate levels (DEBUG / INFO / WARNING /
ERROR). External calls (vision model, TMDB) MUST log request shape and
response status so failed shop-checks are diagnosable from logs alone.

**Rationale**: The pipeline crosses several non-deterministic boundaries
(LLM, OCR, fuzzy matching). Without logs, debugging is guesswork.

### VII. Database Isolation and Backups

PostgreSQL is the only persistent datastore, run in its own Docker container
separate from any server container. The following rules are absolute:

- The live database MUST NEVER be used as the test database. Tests use a
  dedicated test container/port with a `tmpfs` volume; `TEST_DATABASE_URL`
  MUST be configured in `pyproject.toml` under `[tool.pytest.ini_options]`.
- `drop_all` / `create_all` in test fixtures is acceptable ONLY against the
  isolated test DB.
- Any live database MUST have scheduled backups configured (recommended:
  `prodrigestivill/postgres-backup-local` in `docker-compose.yml`, daily
  schedule, 7-day / 4-week / 6-month retention, bind-mounted to `./backups/`,
  with `backups/` listed in `.gitignore`).
- Docker and infrastructure commands (`docker compose up/down`,
  `docker exec`, migration runs) MUST NOT be executed without first asking
  the user.

**Rationale**: A single mistaken `drop_all` against the live catalogue
destroys the seed step's value. Backups and isolation are cheap insurance.

## Technology Standards

The following stack is fixed for the project. Deviation requires a
constitution amendment.

- **Language / runtime**: Python (latest stable supported by `uv`).
- **Package / environment manager**: `uv` (no `pip`, no `poetry`, no
  `requirements.txt` edits by hand).
- **Web framework**: FastAPI.
- **Frontend**: Server-rendered Jinja templates with HTMX. JavaScript only as
  permitted by Principle V.
- **Database**: PostgreSQL in Docker (live + isolated test container, per
  Principle VII).
- **Linting / formatting**: `ruff` (must pass before save).
- **Type checking**: `mypy` (must pass before save).
- **Testing**: `pytest`, with mocked boundaries per Principle I.
- **Vision / LLM models**: Google Gemini 3-series ONLY (e.g.
  `gemini-3-flash-preview`). 2-series models (`gemini-2-*`) are FORBIDDEN —
  they predate the product's accuracy expectations and produce different
  spine-OCR behaviour.
- **Deployment topology**: One container per concern. Server(s) and database
  in separate containers. Personal infrastructure (Coolify / Cloudflare
  tunnel) is the deployment target.

## Development Workflow

- **Pre-save gate**: Code does not leave the editor until `ruff` and `mypy`
  pass and any newly written backend logic has its tests-first artefact.
- **Test discipline**: Fix all failing tests, not just those touching the
  current feature. Pre-existing failures MUST NOT be left unaddressed.
- **Feature gating**: New features (anything beyond what was discussed and
  agreed) require an explicit user confirmation before code is written.
- **Infrastructure gating**: Any Docker / Compose / migration command
  requires explicit user approval first (see Principle VII).
- **Logging gate**: Code review (or self-review) MUST verify that every
  caught exception is logged with context.

## Governance

This constitution supersedes ad-hoc preferences expressed during the project.
When a conflict arises between this document and a casual instruction, this
document wins; the casual instruction either becomes an amendment or is
discarded.

**Amendment procedure**: Edit `.specify/memory/constitution.md`, update the
Sync Impact Report comment at the top, bump the version per the rules below,
and propagate any changes to dependent templates
(`.specify/templates/plan-template.md`, `.specify/templates/spec-template.md`,
`.specify/templates/tasks-template.md`).

**Versioning policy** (semantic):

- **MAJOR**: backward-incompatible removal or redefinition of a principle.
- **MINOR**: new principle, new mandatory section, or materially expanded
  guidance.
- **PATCH**: clarifications, wording, typo fixes.

**Compliance review**: Every plan generated by `/speckit-plan` MUST run a
Constitution Check pass before Phase 0 research and again after Phase 1
design. Violations are listed in the plan's Complexity Tracking table with
explicit justification, or the plan is revised to comply.

**Runtime guidance**: Day-to-day engineering rules (commit hygiene,
prototype-vs-production trade-offs) live alongside this constitution and the
project `CLAUDE.md` files; this document is the authoritative source on
conflict.

**Version**: 1.0.0 | **Ratified**: 2026-04-26 | **Last Amended**: 2026-04-26
