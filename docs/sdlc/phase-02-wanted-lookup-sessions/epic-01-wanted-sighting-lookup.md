# Epic 01: Wanted Sighting Lookup

## Goal
Display a "SPOTTED" indicator on wanted wishlist items that have active shop sightings, and allow tapping to view a modal bottom sheet detailing where and when they were seen.

## Done Criteria Covered
- **DC-1**: Wanted list items display a "SPOTTED" badge/indicator if active sightings exist.
- **DC-2**: Tapping a spotted wanted item opens a bottom sheet with shop names and dates.

## Acceptance Criteria
- **AC-1**: Given a wanted item with active sightings in `SpottedSightings`, when viewing the `WANTED` tab, then the item displays a prominent "SPOTTED" badge with sighting count.
- **AC-2**: Given a spotted wanted item, when tapping on its card or badge, then a bottom sheet opens listing all shop locations where it was spotted with the date last seen.
- **AC-3**: Given multiple sightings across different shops for the same wanted film, when opening the sightings sheet, then each shop location is listed with its formatted date.

## Build Note
- **Tasks Done**:
  - Implemented `WantedSightingsSheet` bottom sheet modal listing all shops and timestamps where a wanted film is spotted, with direct "Bought" and "Gone" actions.
  - Updated `WantedListTab` to query active sightings per item, display orange "SPOTTED (N)" chips, and open `WantedSightingsSheet` on tap.
- **Tests Added**:
  - `test/wanted_lookup_test.dart` (2 tests)
- **Suite Result**: `22 passed, 1 skipped, 0 failed` (`flutter test`).
- **Deviations from Spec**: None.

## Review
- **Verdict**: pass
- **Pass 1 (Conformance)**:
  - AC-1: Proved by `test/wanted_lookup_test.dart` (`yes`)
  - AC-2: Proved by `test/wanted_lookup_test.dart` (`yes`)
  - AC-3: Proved by `test/wanted_lookup_test.dart` (`yes`)
- **Pass 2 (Drift)**: None. Matches `architecture.md`.
- **Pass 3 (Correctness)**: Clean UI hierarchy with brutalist tokens.
