# Shelf Scan Location & Sighting Memory

## Problem
When browsing multiple charity shops over days or weeks, Will spots films or wanted items that he does not buy immediately. Later, he cannot remember which shop had which titles, when he saw them, or whether they are still worth a return trip. He also receives shelf photos from friends/partner and needs to record where they were taken.

## Person
Single-user tool for Will.

## Today's workaround
Relying on mental memory or scrolling through phone camera rolls and messaging threads to guess which shop a photo came from, which fails when checking multiple locations over time.

## Smallest proof
1. Mandatory location tagging on every shelf scan or import: auto-detects GPS/EXIF, suggests saved shops within ~100 yards for 1-tap selection, or accepts single-line manual entry.
2. Active location session: multiple photos snapped during the same shop visit inherit the selected location without re-prompting.
3. Place inventory view: search and browse by place name to see dated spotted titles with "wanted" items pinned at the top.
4. Sighting actions on revisit: one-tap "Bought" (adds to owned collection, removes from wanted list, clears shop sighting) or "Gone" (dismisses sighting only).
5. Wanted list reverse lookup: wanted items indicate if/where they were spotted; tapping shows shop name(s) and date(s).

## Decisions made while we explored
- **Mandatory location selection**: Prompting for location is required per scan session to prevent skipping and guarantee data integrity.
- **Session-based batch tagging**: Photos captured during the same shop trip share the active location so the prompt only happens once per visit.
- **Merge on rescan**: Scanning a shelf at a previously visited shop refreshes the "last seen" date for recognized titles and adds new ones; older unrescanned titles remain until explicitly cleared.
- **Explicit Bought vs Gone actions**: Distinguish buying a wanted film (updates owned library + wanted list) from dismissing a lost item.
- **Photo import fallback**: When importing photos with stripped EXIF GPS (e.g. from messaging apps), prompt with recent saved places and manual search.

## Risks
- **High street shop clustering**: Multiple charity shops often sit within 100 yards of each other. Autocomplete list must clearly show shop names rather than picking a coordinate automatically.
- **Stale inventory drift**: Charity shop inventory turns over rapidly; sightings become obsolete over time without manual revisit checks.

## Feasibility flags
- **EXIF parsing on mobile**: Standard Flutter EXIF plugins extract GPS metadata reliably from photo library assets.
- **Distance calculation (<100 yds)**: Haversine distance on saved shop coordinates is cheap and runs instantly offline.

## Out of scope
- Background proximity alerts or geofence push notifications.
- Interactive turn-by-turn map routing or transit navigation.
- Multi-user inventory sharing or crowdsourced listings.
- Automatic time-based expiration of sightings.

## Open questions
- None blocking architecture.
