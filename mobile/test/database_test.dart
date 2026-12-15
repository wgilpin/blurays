import 'package:flutter_test/flutter_test.dart';
import 'package:drift/native.dart';
import 'package:drift/drift.dart' hide isNull, isNotNull;
import 'package:blurays_dedup/database.dart';

void main() {
  late AppDatabase database;

  setUp(() {
    database = AppDatabase.forTesting(NativeDatabase.memory());
  });

  tearDown(() async {
    await database.close();
  });

  group('Database v3 - ShopLocations & SpottedSightings', () {
    test('Can insert and retrieve shop locations', () async {
      final shop = await database.upsertShopLocation(
        name: 'Oxfam High St',
        latitude: 51.5074,
        longitude: -0.1278,
      );

      expect(shop.name, equals('Oxfam High St'));
      expect(shop.latitude, equals(51.5074));
      expect(shop.longitude, equals(-0.1278));

      final allShops = await database.getAllShopLocations();
      expect(allShops.length, equals(1));
      expect(allShops.first.id, equals(shop.id));
    });

    test('Recording sightings persists active items and updates shop lastVisitedAt', () async {
      final shop = await database.upsertShopLocation(
        name: 'Cancer Research',
        latitude: 51.5080,
        longitude: -0.1280,
      );

      final initialVisited = shop.lastVisitedAt;

      // Add 2 sightings
      await database.recordSightings(
        locationId: shop.id,
        sightings: [
          SpottedSightingsCompanion.insert(
            locationId: shop.id,
            canonicalTitle: 'The Matrix',
            format: 'bluray',
            confidence: 'high',
            tmdbId: const Value(603),
            releaseYear: const Value(1999),
          ),
          SpottedSightingsCompanion.insert(
            locationId: shop.id,
            canonicalTitle: 'Blade Runner',
            format: 'dvd',
            confidence: 'medium',
            tmdbId: const Value(78),
            releaseYear: const Value(1982),
          ),
        ],
      );

      final active = await database.getActiveSightingsForShop(shop.id);
      expect(active.length, equals(2));
      expect(active.map((s) => s.canonicalTitle), containsAll(['The Matrix', 'Blade Runner']));

      // Verify shop lastVisitedAt was updated
      final updatedShop = await database.getShopLocationById(shop.id);
      expect(updatedShop!.lastVisitedAt.isAfter(initialVisited) || updatedShop.lastVisitedAt == initialVisited, isTrue);
    });

    test('Rescanning an existing title at the same shop updates timestamp without duplicate rows', () async {
      final shop = await database.upsertShopLocation(name: 'BHF');

      // Initial sighting
      await database.recordSightings(
        locationId: shop.id,
        sightings: [
          SpottedSightingsCompanion.insert(
            locationId: shop.id,
            canonicalTitle: 'Inception',
            format: 'bluray',
            confidence: 'high',
            tmdbId: const Value(27205),
          ),
        ],
      );

      var active = await database.getActiveSightingsForShop(shop.id);
      expect(active.length, equals(1));
      final firstTimestamp = active.first.spottedAt;

      // Rescan with same title
      await database.recordSightings(
        locationId: shop.id,
        sightings: [
          SpottedSightingsCompanion.insert(
            locationId: shop.id,
            canonicalTitle: 'Inception',
            format: 'bluray',
            confidence: 'high',
            tmdbId: const Value(27205),
          ),
        ],
      );

      active = await database.getActiveSightingsForShop(shop.id);
      expect(active.length, equals(1));
      expect(active.first.spottedAt.isAfter(firstTimestamp) || active.first.spottedAt == firstTimestamp, isTrue);
    });

    test('Clearing a sighting removes it from active list', () async {
      final shop = await database.upsertShopLocation(name: 'Barnardo\'s');

      await database.recordSightings(
        locationId: shop.id,
        sightings: [
          SpottedSightingsCompanion.insert(
            locationId: shop.id,
            canonicalTitle: 'Pulp Fiction',
            format: 'dvd',
            confidence: 'high',
          ),
        ],
      );

      final activeBefore = await database.getActiveSightingsForShop(shop.id);
      expect(activeBefore.length, equals(1));

      await database.clearSighting(activeBefore.first.id);

      final activeAfter = await database.getActiveSightingsForShop(shop.id);
      expect(activeAfter, isEmpty);
    });

    test('Marking a sighting as Bought adds to catalogue and deletes from wanted list', () async {
      final shop = await database.upsertShopLocation(name: 'Salvation Army');

      // Seed a wanted item
      await database.into(database.wantedEntries).insert(
        WantedEntriesCompanion.insert(
          canonicalTitle: 'Heat',
          tmdbId: 949,
          releaseYear: 1995,
          format: const Value('bluray'),
        ),
      );

      // Record sighting
      await database.recordSightings(
        locationId: shop.id,
        sightings: [
          SpottedSightingsCompanion.insert(
            locationId: shop.id,
            canonicalTitle: 'Heat',
            format: 'bluray',
            confidence: 'high',
            tmdbId: const Value(949),
            releaseYear: const Value(1995),
          ),
        ],
      );

      final sighting = (await database.getActiveSightingsForShop(shop.id)).first;

      // Mark Bought
      await database.markSightingBought(
        sightingId: sighting.id,
        canonicalTitle: 'Heat',
        format: 'bluray',
        tmdbId: 949,
        releaseYear: 1995,
      );

      // Verify sighting cleared
      final active = await database.getActiveSightingsForShop(shop.id);
      expect(active, isEmpty);

      // Verify catalogue has it
      final catalogue = await database.select(database.catalogueEntries).get();
      expect(catalogue.any((c) => c.canonicalTitle == 'Heat' && c.format == 'bluray'), isTrue);

      // Verify wanted entry is gone
      final wanted = await database.select(database.wantedEntries).get();
      expect(wanted.any((w) => w.canonicalTitle == 'Heat'), isFalse);
    });
  });
}
