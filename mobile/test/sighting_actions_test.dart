import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:drift/native.dart';
import 'package:drift/drift.dart' hide isNotNull;
import 'package:blurays_dedup/database.dart';
import 'package:blurays_dedup/shops_tab.dart';

void main() {
  late AppDatabase database;

  setUp(() {
    database = AppDatabase.forTesting(NativeDatabase.memory());
  });

  tearDown(() async {
    await database.close();
  });

  group('Epic 03 - Sighting Revisit Actions Widget & Integration Tests', () {
    testWidgets('Tapping GONE clears the sighting and removes it from the shop view', (tester) async {
      final shop = await database.upsertShopLocation(name: 'Oxfam City');

      await database.recordSightings(
        locationId: shop.id,
        sightings: [
          SpottedSightingsCompanion.insert(
            locationId: shop.id,
            canonicalTitle: 'Heat',
            format: 'bluray',
            confidence: 'high',
          ),
        ],
      );

      await tester.pumpWidget(
        MaterialApp(
          home: ShopDetailScreen(
            shop: shop,
            database: database,
          ),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.text('Heat'), findsOneWidget);
      expect(find.text('GONE'), findsOneWidget);

      await tester.tap(find.text('GONE'));
      await tester.pumpAndSettle();

      // UI should update to show empty
      expect(find.text('Heat'), findsNothing);
      expect(find.text('NO ACTIVE DISCS SPOTTED AT THIS SHOP.'), findsOneWidget);

      // DB should have 0 active sightings
      final active = await database.getActiveSightingsForShop(shop.id);
      expect(active, isEmpty);
    });

    testWidgets('Tapping BOUGHT on wanted item updates catalogue, removes from wanted list, and clears sighting', (tester) async {
      final shop = await database.upsertShopLocation(name: 'Oxfam City');

      // Seed wanted item
      await database.into(database.wantedEntries).insert(
        WantedEntriesCompanion.insert(
          canonicalTitle: 'The Matrix',
          tmdbId: 603,
          releaseYear: 1999,
          format: const Value('bluray'),
        ),
      );

      // Seed sighting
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
        ],
      );

      await tester.pumpWidget(
        MaterialApp(
          home: ShopDetailScreen(
            shop: shop,
            database: database,
          ),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.text('The Matrix'), findsOneWidget);
      expect(find.text('BOUGHT'), findsOneWidget);

      await tester.tap(find.text('BOUGHT'));
      await tester.pumpAndSettle();

      // UI updates
      expect(find.text('The Matrix'), findsNothing);

      // 1. Check catalogue has The Matrix (owned)
      final catalogue = await database.select(database.catalogueEntries).get();
      expect(catalogue.any((c) => c.canonicalTitle == 'The Matrix' && c.format == 'bluray'), isTrue);

      // 2. Check wanted list no longer has The Matrix
      final wanted = await database.select(database.wantedEntries).get();
      expect(wanted.any((w) => w.canonicalTitle == 'The Matrix'), isFalse);

      // 3. Check active sightings are empty
      final active = await database.getActiveSightingsForShop(shop.id);
      expect(active, isEmpty);
    });

    testWidgets('Tapping BOUGHT on un-wanted item adds to catalogue and clears sighting', (tester) async {
      final shop = await database.upsertShopLocation(name: 'Oxfam City');

      await database.recordSightings(
        locationId: shop.id,
        sightings: [
          SpottedSightingsCompanion.insert(
            locationId: shop.id,
            canonicalTitle: 'Memento',
            format: 'dvd',
            confidence: 'high',
            releaseYear: const Value(2000),
          ),
        ],
      );

      await tester.pumpWidget(
        MaterialApp(
          home: ShopDetailScreen(
            shop: shop,
            database: database,
          ),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.text('Memento'), findsOneWidget);
      await tester.tap(find.text('BOUGHT'));
      await tester.pumpAndSettle();

      expect(find.text('Memento'), findsNothing);

      // Added to catalogue
      final catalogue = await database.select(database.catalogueEntries).get();
      expect(catalogue.any((c) => c.canonicalTitle == 'Memento' && c.format == 'dvd'), isTrue);

      // Cleared from shop
      final active = await database.getActiveSightingsForShop(shop.id);
      expect(active, isEmpty);
    });
  });
}
