# Epic 02: Shops Directory & Inventory

## Goal
Provide a dedicated `SHOPS` tab in the bottom navigation bar to search saved shops and view each shop's dated inventory with Wanted items pinned to the top.

## Done Criteria Covered
- **DC-4**: `SHOPS` tab displays a searchable list of visited shops with sighting counts and last visit dates.
- **DC-5**: Shop detail screen displays spotted inventory with "Wanted" items pinned to the top.

## Acceptance Criteria
- **AC-1**: Given multiple saved shops, when navigating to the `SHOPS` tab, then each shop is rendered as a brutalist card showing name, last visited date, and total active sightings.
- **AC-2**: Given the shops list, when typing in the search bar, then the list dynamically filters to shops whose names match the query.
- **AC-3**: Given a shop with active sightings, when opening its inventory screen, then any titles matching the user's Wanted list are displayed at the very top with a prominent "WANTED" badge.
- **AC-4**: Given non-wanted sightings, they are listed below the wanted items, displaying format ("Blu-ray" / "DVD"), release year, and the date last spotted.

## Build Note
- **Tasks Done**:
  - Implemented `ShopsTab` with search bar and list of visited shop cards with active disc count badges.
  - Implemented `ShopDetailScreen` displaying dated inventory with Wanted discs pinned to top.
  - Integrated 5-tab `BottomNavigationBar` in `MainNavigationScreen`.
- **Tests Added**:
  - `test/shops_tab_test.dart` (2 tests)
  - `test/shops_inventory_test.dart` (2 tests)
- **Suite Result**: `17 passed, 1 skipped, 0 failed` (`flutter test`).
- **Deviations from Spec**: None.

## Review
- **Verdict**: pass
- **Pass 1 (Conformance)**:
  - AC-1: Proved by `test/shops_tab_test.dart` (`yes`)
  - AC-2: Proved by `test/shops_tab_test.dart` (`yes`)
  - AC-3: Proved by `test/shops_inventory_test.dart` (`yes`)
  - AC-4: Proved by `test/shops_inventory_test.dart` (`yes`)
- **Pass 2 (Drift)**: None. Matches `architecture.md`.
- **Pass 3 (Correctness)**: Clean brutalist theme and state management.
