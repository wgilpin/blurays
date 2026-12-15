# Phases: Shelf Scan Location & Sighting Memory

## Phase 1: Location Capture & Shop Directory
- **Goal:** End-to-end location tagging during shelf scans and inventory management in a dedicated Shops tab.
- **Works after this:** Taking or importing a shelf scan detects GPS/EXIF coordinates, prompts for shop name with nearby suggestions (< 100 yds) or manual text entry, saves recognized discs as active sightings in Drift SQLite, and lets the user browse/search saved shops in a new `SHOPS` navigation tab with dated inventory, wanted items pinned to top, and 1-tap "Bought" or "Gone" actions.
- **Not in this phase:** Wanted list reverse lookup badges, multi-photo session retention across scans.
- **Dependencies:** None.

## Phase 2: Wanted List Lookup & Session Polish
- **Goal:** Connect sightings to the Wanted wishlist and polish the multi-photo scanning experience.
- **Works after this:** Wanted list items show "Spotted" badges and tap to open a sheet detailing which shop(s) have them and when they were seen. Taking sequential photos during a shop visit automatically inherits the active location, and rescanning a previously visited shelf refreshes sighting timestamps without wiping unscanned inventory.
- **Not in this phase:** Background geofencing alerts, turn-by-turn map navigation, multi-user sync.
- **Dependencies:** Phase 1.
