# Test Plan: Phase 2 — Wanted List Lookup & Session Polish

## Coverage Table

| Done Criterion | Description | Test Type | Target File / Seam |
|---|---|---|---|
| **DC-1** | Wanted items show "SPOTTED" badge if active sightings exist | Automated | `test/wanted_lookup_test.dart` (WantedTab widget test) |
| **DC-2** | Tapping spotted wanted item opens sightings bottom sheet | Automated | `test/wanted_lookup_test.dart` (Sightings modal sheet test) |
| **DC-3** | Active shop session is reused across sequential scans | Automated | `test/session_batching_test.dart` (ShopCheckTab session state) |
| **DC-4** | Rescanning refreshes timestamps without wiping un-scanned items | Automated | `test/database_test.dart` (Rescan timestamp query) |

## Gaps
No gaps. Every criterion is covered by automated unit and widget tests.

## Test Runner
Run from workspace root:
```bash
cd mobile && flutter test
```
