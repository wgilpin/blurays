# Phase 1 Data Model: Blu-ray / DVD Charity Shop Dedup App

Two stores: server-side Postgres (canonical), client-side IndexedDB (offline snapshot). All field names and relationships derive from [spec.md](./spec.md) §Key Entities and the decisions in [research.md](./research.md).

---

## Server-side: PostgreSQL

### Table `catalogue_entries`

The user's owned films. One row per (film, format) pair.

| Column | Type | Notes |
| ------ | ---- | ----- |
| `id` | `uuid` PK | Generated server-side. |
| `tmdb_id` | `integer NOT NULL` | TMDB film ID. Canonical key for matching. |
| `canonical_title` | `text NOT NULL` | TMDB primary title at time of entry. Stored for display + offline use. |
| `release_year` | `integer NOT NULL` | TMDB release year. Disambiguates same-title films. |
| `format` | `text NOT NULL CHECK (format IN ('dvd','bluray'))` | The format the user owns. Recognition output `"Blu-ray"` → `"bluray"`, `"DVD"` → `"dvd"`, `"unknown"` → must be resolved by the user during catalogue review (NOT NULL constraint forbids storing an unknown format). |
| `source_confidence` | `text NOT NULL CHECK (source_confidence IN ('high','medium','low'))` | Confidence at the time of catalogue entry (per FR-021). |
| `created_at` | `timestamptz NOT NULL DEFAULT now()` | When this entry was added/replaced. |

**Constraints**:
- `UNIQUE (tmdb_id, format)`: the same film owned on the same format twice would be a data error. Same film on both formats = two rows.

**State transitions**: created on seed/manual-add. Replaced atomically on full re-seed (DELETE + bulk INSERT in one transaction). Edited via PATCH (format change, year correction). Deleted via review-step removal.

### Table `wanted_entries`

The user's wanted list.

| Column | Type | Notes |
| ------ | ---- | ----- |
| `id` | `uuid` PK | |
| `tmdb_id` | `integer NOT NULL UNIQUE` | One wanted entry per film, format-agnostic per FR-019. |
| `canonical_title` | `text NOT NULL` | TMDB primary title at time of add. |
| `release_year` | `integer NOT NULL` | |
| `created_at` | `timestamptz NOT NULL DEFAULT now()` | |

**State transitions**: added by manual entry (TMDB search picker on the client). Removed by deletion. Never auto-modified by a shop check or a catalogue change — Owned beats Wanted at display time only (per spec edge case), but the wanted entry persists.

### Table `recognition_audit_log`

Append-only log of each recognition call. Used for observability (Constitution VI), debugging the feasibility spike, and tracking Gemini/TMDB usage.

| Column | Type | Notes |
| ------ | ---- | ----- |
| `id` | `uuid` PK | |
| `created_at` | `timestamptz NOT NULL DEFAULT now()` | |
| `purpose` | `text NOT NULL CHECK (purpose IN ('seed','shop_check'))` | What the photo was for. |
| `photo_bytes` | `integer NOT NULL` | Size in bytes of the uploaded image. (Photo content NOT stored.) |
| `model_name` | `text NOT NULL` | E.g. `gemini-3-flash-preview`. |
| `gemini_status` | `text NOT NULL` | `ok` / `error:<short>`. |
| `spines_returned` | `integer NOT NULL` | Count of spine entries in the model response. |
| `tmdb_lookups` | `integer NOT NULL` | Count of TMDB queries fired during canonicalisation of this batch. |
| `duration_ms` | `integer NOT NULL` | End-to-end server-side time. |

No FK relationships — this is a flat audit log. Purged manually if it ever grows; no automated retention in v1.

### What is NOT stored server-side

- **Photos**: not persisted (R8). Dev-mode disk cache is content-addressed and lives outside the DB.
- **Past shop check results**: each shop check is computed fresh and discarded. The user does not need history (spec out-of-scope).
- **Edition/cut information**: explicitly collapsed at TMDB lookup (FR-005).
- **Watch status, ratings, notes**: out of scope.

---

## Client-side: IndexedDB

Database name: `blurays`. Single object store per type. No indexes beyond `keyPath` — the dataset is small enough for full-store scans.

### Object store `catalogue_snapshot`

KeyPath: `tmdb_id`. One record per (film, format) pair, mirroring `catalogue_entries`.

```ts
{
  tmdb_id: number;            // primary key component
  format: 'dvd' | 'bluray';   // primary key component (composite via tmdb_id+format)
  canonical_title: string;
  release_year: number;
}
```

**Note**: IndexedDB doesn't support composite primary keys natively in a portable way — implementation will use a string key `${tmdb_id}:${format}` to mirror the `(tmdb_id, format)` Postgres UNIQUE constraint.

### Object store `wanted_snapshot`

KeyPath: `tmdb_id`.

```ts
{
  tmdb_id: number;
  canonical_title: string;
  release_year: number;
}
```

### Object store `meta`

KeyPath: `key`. Holds sync metadata.

```ts
{ key: 'snapshot_version', value: string }      // server-issued version stamp
{ key: 'snapshot_generated_at', value: string } // ISO-8601 timestamp from server
{ key: 'snapshot_synced_at', value: string }    // ISO-8601 timestamp from client
```

The matching code reads `snapshot_synced_at` to surface a "last synced" indicator and warn if it's stale.

---

## Validation rules (derived from spec)

| Rule | Where enforced | Source |
| ---- | -------------- | ------ |
| `format ∈ {dvd, bluray}` | DB CHECK constraint + Pydantic enum | FR-003, FR-004 |
| `confidence ∈ {high, medium, low}` | DB CHECK constraint + Pydantic enum | FR-021 |
| Same film cannot be owned twice in the same format | DB UNIQUE `(tmdb_id, format)` | Implicit data integrity |
| Same film cannot be on the wanted list twice | DB UNIQUE `tmdb_id` | FR-016 |
| Wanted match is format-agnostic | Application logic (lookup by `tmdb_id` only) | FR-019 |
| Edition variants collapse | Server-side via TMDB ID (one ID per film) | FR-005 |
| Owned beats Wanted in display | Client-side matching: check catalogue first, then wanted | Edge case in spec |
| Re-seed is atomic | Single Postgres transaction wrapping DELETE + INSERT | Edge case in spec |

---

## Migrations

`alembic/` will hold the migration that creates the three tables in a single revision: `0001_initial.py`. No retro-compatibility complexity — the project is greenfield.
