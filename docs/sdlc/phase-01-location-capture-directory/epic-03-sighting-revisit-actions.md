# Epic 03: Sighting Revisit Actions

## Goal
Enable clearing sightings on revisit via "Gone" (dismissal) and "Bought" (adds to catalogue, removes from wanted list, and clears sighting).

## Done Criteria Covered
- **DC-6**: Tapping "Gone" on an inventory item removes the sighting from that location.
- **DC-7**: Tapping "Bought" on an inventory item adds it to `CatalogueEntries`, removes it from `WantedEntries` if matched, and clears the sighting.

## Acceptance Criteria
- **AC-1**: Given a spotted item in a shop's inventory, when the user taps "Gone", then the sighting status is set to 'cleared' and immediately disappears from the shop's active inventory.
- **AC-2**: Given a spotted item matching a wanted film, when the user taps "Bought", then the film is inserted into `CatalogueEntries`, deleted from `WantedEntries`, and removed from the active shop sightings in a single atomic transaction.
- **AC-3**: Given a spotted item not on the wanted list, when the user taps "Bought", then the film is inserted into `CatalogueEntries` and removed from the active shop sightings.

## Build Note
- **Tasks Done**:
  - Implemented "Gone" button handler calling `clearSighting` to clear the sighting row from the active list.
  - Implemented "Bought" button handler calling `markSightingBought` to add the item to `CatalogueEntries`, remove it from `WantedEntries` if matched, and update sighting status to `bought`.
  - Added unit/widget integration tests covering all revisit actions.
- **Tests Added**:
  - `test/sighting_actions_test.dart` (3 tests)
- **Suite Result**: `20 passed, 1 skipped, 0 failed` (`flutter test`).
- **Deviations from Spec**: None.

## Review
- **Verdict**: pass
- **Pass 1 (Conformance)**:
  - AC-1: Proved by `test/sighting_actions_test.dart` (`yes`)
  - AC-2: Proved by `test/sighting_actions_test.dart` (`yes`)
  - AC-3: Proved by `test/sighting_actions_test.dart` (`yes`)
- **Pass 2 (Drift)**: None. Matches `architecture.md`.
- **Pass 3 (Correctness)**: Database transactions maintain consistency across catalogue, wanted list, and sightings.
