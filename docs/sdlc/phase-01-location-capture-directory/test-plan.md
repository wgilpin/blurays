# Test Plan: Phase 1 — Location Capture & Shop Directory

## Coverage Table

| Done Criterion | Description | Test Type | Target File / Seam |
|---|---|---|---|
| **DC-1** | Drift schema v3 tables (`ShopLocations`, `SpottedSightings`) & migration | Automated | `test/database_test.dart` (Schema migrations & CRUD queries) |
| **DC-2** | Location extraction & < 100yd proximity suggestions with manual fallback | Automated | `test/location_service_test.dart` (Haversine & nearest matches) |
| **DC-3** | Shelf scan saves recognized items to `SpottedSightings` | Automated | `test/shop_check_persistence_test.dart` (Scan completion persistence) |
| **DC-4** | `SHOPS` tab lists visited shops with search filter | Automated | `test/shops_tab_test.dart` (ShopsTab widget & search) |
| **DC-5** | Shop inventory view pins Wanted items at top | Automated | `test/shops_inventory_test.dart` (Inventory list & wanted sorting) |
| **DC-6** | "Gone" action clears sighting | Automated | `test/sighting_actions_test.dart` (Sighting removal) |
| **DC-7** | "Bought" action adds to catalogue, removes from wanted, clears sighting | Automated | `test/sighting_actions_test.dart` (Purchase transaction) |

## Gaps
No gaps. Every done criterion is covered by automated unit and widget tests.

## Test Runner
Run from workspace root:
```bash
cd mobile && flutter test
```
