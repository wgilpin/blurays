# Epic 01: Location Capture & Persistence

## Goal
Extract coordinates on shelf scan capture/import, prompt for a location name with nearby suggestions (< 100 yds) or manual entry, and persist recognized spines as active sightings in Drift SQLite.

## Done Criteria Covered
- **DC-1**: Database persists `ShopLocations` and `SpottedSightings` with Drift schema migration.
- **DC-2**: Coordinates extraction and prompt with < 100yd proximity suggestions and manual text entry.
- **DC-3**: Shelf scan completion persists recognized items as active `SpottedSightings`.

## Acceptance Criteria
- **AC-1**: Given GPS coordinates, when querying nearby shops, then any saved shop within 91.44 meters (~100 yds) is returned sorted by ascending distance.
- **AC-2**: Given an image with stripped EXIF GPS, when prompted for location, then a single-line text field and a list of recently visited shops are presented.
- **AC-3**: Given a shelf scan session with a selected location "Oxfam High St", when the scan recognizes 3 spines, then 3 corresponding active rows are inserted into `SpottedSightings` referenced by the shop's UUID.
- **AC-4**: Given an existing Drift database at schema version 2, when upgrading to version 3, then `ShopLocations` and `SpottedSightings` tables are created without affecting existing `CatalogueEntries` or `WantedEntries`.

## Build Note
- **Tasks Done**:
  - Implemented `LocationService` with Haversine distance calculator (< 100 yds) and EXIF GPS parser.
  - Implemented Drift schema version 3 with `ShopLocations` and `SpottedSightings` tables and CRUD queries.
  - Built `LocationPickerModal` with nearby recommendations, recent shop chips, and manual text entry.
  - Integrated location prompting and automatic sightings recording into `ShopCheckTab` in `main.dart`.
- **Tests Added**:
  - `test/location_service_test.dart` (5 tests)
  - `test/database_test.dart` (5 tests)
  - `test/shop_check_persistence_test.dart` (3 tests)
- **Suite Result**: `13 passed, 1 skipped, 0 failed` (`flutter test`).
- **Deviations from Spec**: None.

## Review
- **Verdict**: pass
- **Pass 1 (Conformance)**:
  - AC-1: Proved by `test/location_service_test.dart` (`yes`)
  - AC-2: Proved by `test/shop_check_persistence_test.dart` (`yes`)
  - AC-3: Proved by `test/shop_check_persistence_test.dart` (`yes`)
  - AC-4: Proved by `test/database_test.dart` (`yes`)
- **Pass 2 (Drift)**: None. Matches `architecture.md` and `concept.md`.
- **Pass 3 (Correctness)**: No regressions. Effective Dart documentation preserved.
