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

  group('Epic 02 - ShopsTab Directory & Search Widget Tests', () {
    testWidgets('Displays all saved shops with names and sighting count badges', (tester) async {
      final shopA = await database.upsertShopLocation(name: 'Oxfam Central');
      final shopB = await database.upsertShopLocation(name: 'Cancer Research');

      // Add 2 sightings to shopA
      await database.recordSightings(
        locationId: shopA.id,
        sightings: [
          SpottedSightingsCompanion.insert(
            locationId: shopA.id,
            canonicalTitle: 'Casino Royale',
            format: 'bluray',
            confidence: 'high',
          ),
          SpottedSightingsCompanion.insert(
            locationId: shopA.id,
            canonicalTitle: 'Skyfall',
            format: 'bluray',
            confidence: 'high',
          ),
        ],
      );

      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: ShopsTab(database: database),
          ),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.text('OXFAM CENTRAL'), findsOneWidget);
      expect(find.text('CANCER RESEARCH'), findsOneWidget);
      expect(find.text('2 DISCS'), findsOneWidget);
      expect(find.text('0 DISCS'), findsOneWidget);
    });

    testWidgets('Search field filters shops by name dynamically', (tester) async {
      await database.upsertShopLocation(name: 'Oxfam Central');
      await database.upsertShopLocation(name: 'Oxfam North');
      await database.upsertShopLocation(name: 'British Heart Foundation');

      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: ShopsTab(database: database),
          ),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.text('OXFAM CENTRAL'), findsOneWidget);
      expect(find.text('OXFAM NORTH'), findsOneWidget);
      expect(find.text('BRITISH HEART FOUNDATION'), findsOneWidget);

      // Search "Heart"
      await tester.enterText(find.byType(TextField), 'Heart');
      await tester.pumpAndSettle();

      expect(find.text('OXFAM CENTRAL'), findsNothing);
      expect(find.text('OXFAM NORTH'), findsNothing);
      expect(find.text('BRITISH HEART FOUNDATION'), findsOneWidget);

      // Clear search
      await tester.tap(find.byIcon(Icons.clear));
      await tester.pumpAndSettle();

      expect(find.text('OXFAM CENTRAL'), findsOneWidget);
      expect(find.text('OXFAM NORTH'), findsOneWidget);
      expect(find.text('BRITISH HEART FOUNDATION'), findsOneWidget);
    });
  });
}
