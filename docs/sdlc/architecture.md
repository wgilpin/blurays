# Architecture: Shelf Scan Location & Sighting Memory

## Shape
The system extends the standalone Flutter client (`mobile/`) with location-aware inventory tracking and local Drift SQLite persistence.

```
                    ┌────────────────────────┐
                    │     ShopCheckTab       │
                    │ (Mandatory Loc Banner) │
                    └───────────┬────────────┘
                                │
                                ▼
                    ┌────────────────────────┐
                    │    LocationService     │
                    │  (GPS / EXIF / Dist)   │
                    └───────────┬────────────┘
                                │
        ┌───────────────────────┼───────────────────────┐
        ▼                       ▼                       ▼
┌──────────────┐        ┌──────────────┐        ┌──────────────┐
│  ShopsTab    │        │  WantedTab   │        │ CatalogueTab │
│ (Shop Lists, │        │  (Sightings  │        │ (Owned Discs │
│  Bought/Gone)│        │   Badges)    │        │  Dedup Base) │
└───────┬──────┘        └───────┬──────┘        └───────┬──────┘
        │                       │                       │
        └───────────────────────┼───────────────────────┘
                                ▼
                    ┌────────────────────────┐
                    │   AppDatabase (Drift)  │
                    │   - ShopLocations      │
                    │   - SpottedSightings   │
                    │   - CatalogueEntries   │
                    │   - WantedEntries      │
                    └────────────────────────┘
```

### Components
1. **`LocationService`**: Retrieves device GPS coordinates via `geolocator`, extracts EXIF GPS tags from imported photos, and computes Haversine distance against saved locations.
2. **`LocationSession`**: In-memory session manager that retains the active shop across sequential camera snaps in the same visit.
3. **`AppDatabase` (Drift Schema v3)**: Adds `ShopLocations` and `SpottedSightings` tables with migration and relational queries.
4. **`ShopCheckTab`**: Integrates mandatory location confirmation banner before/during shelf analysis.
5. **`ShopsTab` (New 5th Nav Tab)**: Searchable list of saved charity shops, viewing dated inventories with wanted items pinned to top, and "Bought" / "Gone" quick actions.
6. **`WantedListTab`**: Reverse lookup showing spotted badge and modal bottom sheet with shop names and dates.

## Stack
- **Language**: Dart 3.12+ / Flutter SDK
- **Framework**: Flutter Mobile (Android/iOS)
- **Database**: SQLite via Drift (`drift: ^2.20.0`, `drift_dev: ^2.20.0`, `sqlite3_flutter_libs: ^0.5.24`)
- **Location & Metadata**: `geolocator: ^13.0.0`, `exif: ^3.3.0`
- **Vision / AI**: `google_generative_ai: ^0.4.0` (Gemini Flash)
- **Test Runner**: `cd mobile && flutter test`

## Data
### Entities & Relations
```
ShopLocations (1) ───< (N) SpottedSightings
                             │
                             ├─ matched with ─> WantedEntries (by tmdbId / title)
                             └─ matched with ─> CatalogueEntries (by tmdbId / title)
```

1. **`ShopLocations`**:
   - `id`: Text (UUID, PK)
   - `name`: Text
   - `latitude`: Real (nullable)
   - `longitude`: Real (nullable)
   - `createdAt`: DateTime
   - `lastVisitedAt`: DateTime

2. **`SpottedSightings`**:
   - `id`: Text (UUID, PK)
   - `locationId`: Text (FK -> ShopLocations.id)
   - `tmdbId`: Int (nullable)
   - `canonicalTitle`: Text
   - `releaseYear`: Int (nullable)
   - `format`: Text ("bluray" | "dvd")
   - `confidence`: Text ("high" | "medium" | "low")
   - `status`: Text ("active" | "cleared" | "bought")
   - `spottedAt`: DateTime
   - `createdAt`: DateTime

## The Hard Part
- **Clustered High Street Charity Shops (< 100 yds)**: Multiple charity shops frequently cluster within 50–100 yards of each other.
  - *Handling:* The app never silently auto-assigns coordinates. It queries saved shops within 100 yards using the Haversine formula, presents them in a 1-tap chip/list sorted by proximity with the closest pre-selected, and provides a single-line input field to create a new shop name.
- **EXIF Stripping on Chat-Shared Photos**: Photos shared via WhatsApp or Messenger lose all EXIF GPS data.
  - *Handling:* When EXIF GPS is absent, the app presents a quick-pick list of recently visited shops and a search box.

## Scale
- Single user (Will).
- Data scale: ~50–200 shops, ~500–3,000 sightings.
- All spatial filtering (< 100 yds) and text searching execute in memory/Drift in < 1ms.

## Failure Modes & Offline Resilience
- **GPS Unavailable / Denied**: Graceful degradation to manual text entry and recent shop quick-picks; never crashes or blocks scanning.
- **Offline in Poor Signal Areas**: Location capture, distance calculation, database persistence, and wanted/owned matching operate 100% offline without network connectivity.
- **Migration Safety**: Drift `schemaVersion = 3` migration creates `ShopLocations` and `SpottedSightings` tables without touching existing `CatalogueEntries` or `WantedEntries`.
