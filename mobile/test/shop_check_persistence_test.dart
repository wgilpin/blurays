import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:drift/native.dart';
import 'package:drift/drift.dart' hide isNotNull;
import 'package:blurays_dedup/database.dart';
import 'package:blurays_dedup/location_picker_modal.dart';
import 'package:blurays_dedup/matching.dart';

void main() {
  late AppDatabase database;

  setUp(() {
    database = AppDatabase.forTesting(NativeDatabase.memory());
  });

  tearDown(() async {
    await database.close();
  });

  group('Epic 01 - Location Picker & Scan Persistence Tests', () {
    testWidgets('LocationPickerModal renders nearby suggestions (<100 yds)', (tester) async {
      // Seed a nearby shop
      await database.upsertShopLocation(
        name: 'Oxfam Close',
        latitude: 51.5082,
        longitude: -0.1281,
      );

      ShopLocation? selected;

      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: Builder(
              builder: (context) => ElevatedButton(
                onPressed: () async {
                  selected = await LocationPickerModal.show(
                    context,
                    database: database,
                    latitude: 51.5080,
                    longitude: -0.1281,
                  );
                },
                child: const Text('OPEN PICKER'),
              ),
            ),
          ),
        ),
      );

      await tester.tap(find.text('OPEN PICKER'));
      await tester.pumpAndSettle();

      expect(find.text('TAG SHOP LOCATION'), findsOneWidget);
      expect(find.text('NEARBY SUGGESTIONS (< 100 YDS)'), findsOneWidget);
      expect(find.text('Oxfam Close'), findsOneWidget);

      await tester.tap(find.text('Oxfam Close'));
      await tester.pumpAndSettle();

      expect(selected, isNotNull);
      expect(selected!.name, equals('Oxfam Close'));
    });

    testWidgets('LocationPickerModal allows manual single-line shop entry', (tester) async {
      ShopLocation? selected;

      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: Builder(
              builder: (context) => ElevatedButton(
                onPressed: () async {
                  selected = await LocationPickerModal.show(
                    context,
                    database: database,
                    latitude: null,
                    longitude: null,
                  );
                },
                child: const Text('OPEN PICKER'),
              ),
            ),
          ),
        ),
      );

      await tester.tap(find.text('OPEN PICKER'));
      await tester.pumpAndSettle();

      expect(find.text('NO GPS DETECTED — SELECT OR ENTER NAME'), findsOneWidget);

      await tester.enterText(find.byType(TextField), 'British Heart Foundation');
      await tester.pumpAndSettle();

      await tester.tap(find.text('USE THIS SHOP'));
      await tester.pumpAndSettle();

      expect(selected, isNotNull);
      expect(selected!.name, equals('British Heart Foundation'));

      final allShops = await database.getAllShopLocations();
      expect(allShops.any((s) => s.name == 'British Heart Foundation'), isTrue);
    });

    test('Scan results can be persisted into database as SpottedSightings', () async {
      final shop = await database.upsertShopLocation(name: 'Shelter Shop');

      final canonicalisedSpines = [
        CanonicalSpine(
          spine: RecognisedSpine(rawTitle: 'Alien', year: 1979, formatGuess: 'bluray', confidence: 'high'),
          canonicalTitle: 'Alien',
          releaseYear: 1979,
          tmdbId: 348,
        ),
        CanonicalSpine(
          spine: RecognisedSpine(rawTitle: 'Aliens', year: 1986, formatGuess: 'dvd', confidence: 'medium'),
          canonicalTitle: 'Aliens',
          releaseYear: 1986,
          tmdbId: 679,
        ),
      ];

      // Convert canonicalised spines to companions
      final companions = canonicalisedSpines.map((c) => SpottedSightingsCompanion.insert(
        locationId: shop.id,
        canonicalTitle: c.canonicalTitle ?? c.spine.rawTitle,
        format: c.spine.formatGuess ?? 'bluray',
        confidence: c.spine.confidence,
        tmdbId: Value(c.tmdbId),
        releaseYear: Value(c.releaseYear),
      )).toList();

      await database.recordSightings(
        locationId: shop.id,
        sightings: companions,
      );

      final active = await database.getActiveSightingsForShop(shop.id);
      expect(active.length, equals(2));
      expect(active.map((s) => s.canonicalTitle), containsAll(['Alien', 'Aliens']));
    });
  });
}
