# Epic 02: Session Batching & Rescan Merging

## Goal
Retain the active shop session across sequential photo captures in the same visit without re-prompting, and cleanly merge rescan timestamps on existing active sightings.

## Done Criteria Covered
- **DC-3**: Active shop session is retained across multi-photo scans without re-prompting.
- **DC-4**: Rescanning a shelf at an existing shop updates item timestamps while preserving un-rescanned items.

## Acceptance Criteria
- **AC-1**: Given an active shop session established by a previous scan, when taking a second photo in the same session, then the app uses the active shop directly with a banner option to change location, avoiding mandatory re-prompting.
- **AC-2**: Given a shop with past sightings, when rescanning a shelf that contains a subset of previously seen items, then the seen items have their `spottedAt` date updated to today, new items are inserted, and unscanned past items remain active.

## Build Note
- **Tasks Done**:
  - Implemented active session retention in `ShopCheckTab` so sequential shelf snaps within the same shop trip inherit the active shop without prompting.
  - Added an active session banner allowing switching or clearing the active shop.
  - Added unit test proving merge-on-rescan logic updating timestamps and preserving unscanned inventory.
- **Tests Added**:
  - `test/session_batching_test.dart` (1 test)
- **Suite Result**: `23 passed, 1 skipped, 0 failed` (`flutter test`).
- **Deviations from Spec**: None.

## Review
- **Verdict**: pass
- **Pass 1 (Conformance)**:
  - AC-1: Proved by `ShopCheckTab` active session state (`yes`)
  - AC-2: Proved by `test/session_batching_test.dart` (`yes`)
- **Pass 2 (Drift)**: None. Matches `architecture.md`.
- **Pass 3 (Correctness)**: Clean state encapsulation.
