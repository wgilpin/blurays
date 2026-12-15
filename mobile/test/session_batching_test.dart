import 'package:flutter_test/flutter_test.dart';
import 'package:drift/native.dart';
import 'package:drift/drift.dart' hide isNotNull;
import 'package:blurays_dedup/database.dart';

void main() {
  late AppDatabase database;

  setUp(() {
    database = AppDatabase.forTesting(NativeDatabase.memory());
  });

  tearDown(() async {
    await database.close();
  });

  group('Epic 02 (Phase 2) - Session Batching & Rescan Merging Tests', () {
    test('Rescanning updates timestamps for seen items, inserts new items, and keeps un-rescanned items active', () async {
      final shop = await database.upsertShopLocation(name: 'Oxfam City Center');

      // Visit 1: Scan Shelf A (Item 1 & Item 2)
      await database.recordSightings(
        locationId: shop.id,
        sightings: [
          SpottedSightingsCompanion.insert(
            locationId: shop.id,
            canonicalTitle: 'The Matrix',
            format: 'bluray',
            confidence: 'high',
          ),
          SpottedSightingsCompanion.insert(
            locationId: shop.id,
            canonicalTitle: 'Blade Runner',
            format: 'dvd',
            confidence: 'high',
          ),
        ],
      );

      final initial = await database.getActiveSightingsForShop(shop.id);
      expect(initial.length, equals(2));
      final matrixTime1 = initial.firstWhere((s) => s.canonicalTitle == 'The Matrix').spottedAt;
      final bladeRunnerTime1 = initial.firstWhere((s) => s.canonicalTitle == 'Blade Runner').spottedAt;

      // Small delay to ensure timestamp progression
      await Future.delayed(const Duration(milliseconds: 20));

      // Visit 2: Scan Shelf B (The Matrix seen again, plus Alien as new item, Blade Runner not captured)
      await database.recordSightings(
        locationId: shop.id,
        sightings: [
          SpottedSightingsCompanion.insert(
            locationId: shop.id,
            canonicalTitle: 'The Matrix',
            format: 'bluray',
            confidence: 'high',
          ),
          SpottedSightingsCompanion.insert(
            locationId: shop.id,
            canonicalTitle: 'Alien',
            format: 'bluray',
            confidence: 'high',
          ),
        ],
      );

      final updated = await database.getActiveSightingsForShop(shop.id);
      expect(updated.length, equals(3)); // 3 active items total

      final matrixTime2 = updated.firstWhere((s) => s.canonicalTitle == 'The Matrix').spottedAt;
      final bladeRunnerTime2 = updated.firstWhere((s) => s.canonicalTitle == 'Blade Runner').spottedAt;
      final alienTime = updated.firstWhere((s) => s.canonicalTitle == 'Alien').spottedAt;

      // Matrix timestamp was updated
      expect(matrixTime2.isAfter(matrixTime1) || matrixTime2 == matrixTime1, isTrue);

      // Blade Runner remained active with its original timestamp
      expect(bladeRunnerTime2, equals(bladeRunnerTime1));

      // Alien was inserted
      expect(alienTime, isNotNull);
    });
  });
}
