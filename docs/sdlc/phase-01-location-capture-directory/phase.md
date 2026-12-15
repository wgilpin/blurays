# Phase 1: Location Capture & Shop Directory

## Goal
End-to-end location tagging during shelf scans and inventory management in a dedicated Shops tab.

## Done Criteria
- **DC-1**: Database persists `ShopLocations` (name, lat, lon, timestamps) and `SpottedSightings` (locationId, title, tmdbId, year, format, confidence, status, spottedAt) with Drift schema migration.
- **DC-2**: When scanning a shelf or importing an image, the app extracts GPS/EXIF coordinates and prompts for a location name, displaying saved shops within ~100 yards sorted by distance, with single-line manual name entry fallback.
- **DC-3**: Completing a shelf scan persists all recognized spines as active `SpottedSightings` tagged with the selected `locationId` and current date.
- **DC-4**: A 5th tab `SHOPS` in the bottom navigation bar displays a searchable list of all visited shops with their last visit date and sighting counts.
- **DC-5**: Selecting a shop in `SHOPS` displays its spotted inventory sorted with "Wanted" items pinned to the top, showing format, release year, and spotted date.
- **DC-6**: Tapping "Gone" on a shop inventory item clears the sighting from that location.
- **DC-7**: Tapping "Bought" on a shop inventory item adds the title to `CatalogueEntries`, removes it from `WantedEntries` if matched, and clears the sighting.

## Epics
1. **`epic-01-location-capture-persistence`**: Location extraction, proximity matching (< 100 yds), and scan persistence. (Covers DC-1, DC-2, DC-3)
2. **`epic-02-shops-directory-inventory`**: Dedicated `SHOPS` tab, place search, and dated inventory view with wanted discs pinned to top. (Covers DC-4, DC-5)
3. **`epic-03-sighting-revisit-actions`**: Revisit clearing actions ("Bought" and "Gone") with database synchronization. (Covers DC-6, DC-7)

## Exclusions
- Wanted list reverse lookup badges and bottom sheets (Phase 2).
- Multi-photo session inheritance across scans (Phase 2).
- Background geofencing alerts, turn-by-turn map navigation, multi-user sync (Out of scope).
