# Phase 2: Wanted List Lookup & Session Polish

## Goal
Connect sightings to the Wanted wishlist and polish the multi-photo scanning experience with active session retention.

## Done Criteria
- **DC-1**: Wanted list items display a "SPOTTED" badge/indicator if any active sightings exist for that title or TMDB ID.
- **DC-2**: Tapping a spotted wanted item opens a bottom sheet detailing all shop locations and dates where it was seen.
- **DC-3**: When scanning multiple photos in sequence during a shop visit, the active shop is retained across photos without re-prompting.
- **DC-4**: Rescanning a shelf at an existing shop location refreshes the `spottedAt` timestamp for recognized items while preserving un-rescanned items.

## Epics
1. **`epic-01-wanted-sighting-lookup`**: Wanted list spotted badge and reverse lookup bottom sheet. (Covers DC-1, DC-2)
2. **`epic-02-session-batching-merge`**: Active location session retention and rescan merge logic. (Covers DC-3, DC-4)

## Exclusions
- Background geofencing alerts or proximity notifications.
- Turn-by-turn map routing or directions.
- Multi-user syncing or sharing.
