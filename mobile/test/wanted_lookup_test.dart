import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:drift/native.dart';
import 'package:drift/drift.dart' hide isNotNull;
import 'package:blurays_dedup/database.dart';
import 'package:blurays_dedup/wanted_sightings_sheet.dart';

void main() {
  late AppDatabase database;

  setUp(() {
    database = AppDatabase.forTesting(NativeDatabase.memory());
  });

  tearDown(() async {
    await database.close();
  });

  group('Epic 01 (Phase 2) - Wanted Sighting Lookup Tests', () {
    testWidgets('WantedSightingsSheet renders shops and dates for spotted wanted item', (tester) async {
      final shop1 = await database.upsertShopLocation(name: 'Oxfam City');
      final shop2 = await database.upsertShopLocation(name: 'Barnardo\'s West');

      // Seed wanted item
      final wantedId = await database.into(database.wantedEntries).insert(
        WantedEntriesCompanion.insert(
          canonicalTitle: 'Pulp Fiction',
          tmdbId: 680,
          releaseYear: 1994,
          format: const Value('bluray'),
        ),
      );
      final wanted = (await database.select(database.wantedEntries).get()).first;

      // Seed 2 sightings in different shops
      await database.recordSightings(
        locationId: shop1.id,
        sightings: [
          SpottedSightingsCompanion.insert(
            locationId: shop1.id,
            canonicalTitle: 'Pulp Fiction',
            format: 'bluray',
            confidence: 'high',
            tmdbId: const Value(680),
          ),
        ],
      );

      await database.recordSightings(
        locationId: shop2.id,
        sightings: [
          SpottedSightingsCompanion.insert(
            locationId: shop2.id,
            canonicalTitle: 'Pulp Fiction',
            format: 'bluray',
            confidence: 'medium',
            tmdbId: const Value(680),
          ),
        ],
      );

      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: Builder(
              builder: (ctx) => ElevatedButton(
                onPressed: () => WantedSightingsSheet.show(ctx, entry: wanted, database: database),
                child: const Text('OPEN SHEET'),
              ),
            ),
          ),
        ),
      );

      await tester.tap(find.text('OPEN SHEET'));
      await tester.pumpAndSettle();

      expect(find.text('PULP FICTION'), findsOneWidget);
      expect(find.text('OXFAM CITY'), findsOneWidget);
      expect(find.text('BARNARDO\'S WEST'), findsOneWidget);
      expect(find.text('BLU-RAY'), findsNWidgets(2));
      expect(find.text('BOUGHT'), findsNWidgets(2));
      expect(find.text('GONE'), findsNWidgets(2));
    });

    testWidgets('Tapping BOUGHT in WantedSightingsSheet updates catalogue and deletes wanted entry', (tester) async {
      final shop = await database.upsertShopLocation(name: 'Salvation Army');

      await database.into(database.wantedEntries).insert(
        WantedEntriesCompanion.insert(
          canonicalTitle: 'Inception',
          tmdbId: 27205,
          releaseYear: 2010,
          format: const Value('bluray'),
        ),
      );
      final wanted = (await database.select(database.wantedEntries).get()).first;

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

      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: Builder(
              builder: (ctx) => ElevatedButton(
                onPressed: () => WantedSightingsSheet.show(ctx, entry: wanted, database: database),
                child: const Text('OPEN SHEET'),
              ),
            ),
          ),
        ),
      );

      await tester.tap(find.text('OPEN SHEET'));
      await tester.pumpAndSettle();

      expect(find.text('BOUGHT'), findsOneWidget);
      await tester.tap(find.text('BOUGHT'));
      await tester.pumpAndSettle();

      // Verify catalogue contains Inception
      final cat = await database.select(database.catalogueEntries).get();
      expect(cat.any((c) => c.canonicalTitle == 'Inception'), isTrue);

      // Verify wanted is empty
      final allWanted = await database.select(database.wantedEntries).get();
      expect(allWanted, isEmpty);
    });
  });
}
