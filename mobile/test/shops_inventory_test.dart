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

  group('Epic 02 - ShopDetailScreen Inventory & Wanted Pinning Tests', () {
    testWidgets('Pins Wanted items at the top with WANTED badge and lists other items below', (tester) async {
      final shop = await database.upsertShopLocation(name: 'Oxfam West');

      // Seed wanted item
      await database.into(database.wantedEntries).insert(
        WantedEntriesCompanion.insert(
          canonicalTitle: 'Interstellar',
          tmdbId: 157336,
          releaseYear: 2014,
          format: const Value('bluray'),
        ),
      );

      // Seed 3 sightings: 1 wanted, 2 other
      await database.recordSightings(
        locationId: shop.id,
        sightings: [
          SpottedSightingsCompanion.insert(
            locationId: shop.id,
            canonicalTitle: 'Interstellar',
            format: 'bluray',
            confidence: 'high',
            tmdbId: const Value(157336),
            releaseYear: const Value(2014),
          ),
          SpottedSightingsCompanion.insert(
            locationId: shop.id,
            canonicalTitle: 'Batman Begins',
            format: 'dvd',
            confidence: 'high',
            tmdbId: const Value(272),
            releaseYear: const Value(2005),
          ),
          SpottedSightingsCompanion.insert(
            locationId: shop.id,
            canonicalTitle: 'The Dark Knight',
            format: 'bluray',
            confidence: 'high',
            tmdbId: const Value(155),
            releaseYear: const Value(2008),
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

      // Check header
      expect(find.text('OXFAM WEST'), findsOneWidget);

      // Check Wanted banner
      expect(find.text('WANTED DISCS FOUND HERE (1)'), findsOneWidget);
      expect(find.text('Interstellar'), findsOneWidget);

      // Check other items
      expect(find.text('OTHER SPOTTED DISCS (2)'), findsOneWidget);
      expect(find.text('Batman Begins'), findsOneWidget);
      expect(find.text('The Dark Knight'), findsOneWidget);

      // Verify format badges
      expect(find.text('BLU-RAY'), findsNWidgets(2));
      expect(find.text('DVD'), findsOneWidget);
    });

    testWidgets('Filtering inventory by title narrows displayed sightings', (tester) async {
      final shop = await database.upsertShopLocation(name: 'Oxfam West');

      await database.recordSightings(
        locationId: shop.id,
        sightings: [
          SpottedSightingsCompanion.insert(
            locationId: shop.id,
            canonicalTitle: 'Alien',
            format: 'bluray',
            confidence: 'high',
          ),
          SpottedSightingsCompanion.insert(
            locationId: shop.id,
            canonicalTitle: 'Aliens',
            format: 'bluray',
            confidence: 'high',
          ),
          SpottedSightingsCompanion.insert(
            locationId: shop.id,
            canonicalTitle: 'Predator',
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

      expect(find.text('Alien'), findsOneWidget);
      expect(find.text('Aliens'), findsOneWidget);
      expect(find.text('Predator'), findsOneWidget);

      await tester.enterText(find.byType(TextField), 'Pred');
      await tester.pumpAndSettle();

      expect(find.text('Alien'), findsNothing);
      expect(find.text('Aliens'), findsNothing);
      expect(find.text('Predator'), findsOneWidget);
    });
  });
}
