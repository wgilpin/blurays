# Project Context

> [!WARNING]
> **DEPRECATION NOTICE**: The Python backend/FastAPI web application (in `src/`) is deprecated. Future edits and feature development should focus exclusively on the local Flutter application located in the `mobile/` directory.

<!-- SPECKIT START -->
Active plan: [specs/001-blu-ray-dedup-app/plan.md](specs/001-blu-ray-dedup-app/plan.md)

Read the plan for technologies, project structure, shell commands, and other
important context. Companion artefacts in the same directory:

- `spec.md` — feature specification
- `research.md` — Phase 0 decisions (vision model, prompt design, sync strategy, etc.)
- `data-model.md` — Postgres + IndexedDB schema
- `contracts/http-api.md` — FastAPI endpoint contracts
- `contracts/client-storage.md` — IndexedDB layout and sync/match protocols
- `quickstart.md` — local dev setup and common operations
- `checklists/requirements.md` — spec quality checklist
<!-- SPECKIT END -->

## Dart & Flutter Guidelines
- **Effective Dart Documentation**: Always write standard documentation comments (`///`) for all public API boundaries, classes, fields, and helper functions in accordance with [Effective Dart: Documentation](https://dart.dev/effective-dart/documentation).
- **Asynchronous Context Checks**: Ensure that any use of `BuildContext` across asynchronous gaps is guarded with `mounted` or `context.mounted` checks to avoid build analysis failures.
- **Brutalist Theme Integrity**: Adhere strictly to the sepia industrial brutalist UI aesthetic utilizing existing widgets like `SepiaButton` and `BrutalistBanner`.

## AI Model Build Dependency (Models Watcher)
- Never hardcode AI model IDs in source code.
- `mobile/android/app/build.gradle.kts` reads `GOOGLE_FAST_MODEL` at build time from `/Users/will/projects/models/output/.env-model` (maintained weekly by Models Watcher) and exposes it via `BuildConfig.GOOGLE_FAST_MODEL` (bridged to Flutter via `ModelConfig`).
- On machines without Models Watcher, pass `-PGOOGLE_FAST_MODEL=<model-id>` to Gradle (or `--dart-define=GOOGLE_FAST_MODEL=<model-id>` for Flutter builds). The Android build intentionally fails if `GOOGLE_FAST_MODEL` is missing.
