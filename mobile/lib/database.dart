import 'dart:io';
import 'package:drift/drift.dart';
import 'package:drift/native.dart';
import 'package:path_provider/path_provider.dart';
import 'package:path/path.dart' as p;
import 'package:uuid/uuid.dart';

part 'database.g.dart';

// Catalogue Entries Table (owned inventory)
class CatalogueEntries extends Table {
  TextColumn get id => text().clientDefault(() => const Uuid().v4())();
  IntColumn get tmdbId => integer().nullable()();
  TextColumn get canonicalTitle => text()();
  IntColumn get releaseYear => integer().nullable()();
  TextColumn get format => text()(); // "dvd" or "bluray"
  TextColumn get sourceConfidence => text()(); // "high", "medium", "low"
  DateTimeColumn get createdAt => dateTime().withDefault(currentDateAndTime)();

  @override
  Set<Column> get primaryKey => {id};
}

// Wanted Entries Table (wishlist)
class WantedEntries extends Table {
  TextColumn get id => text().clientDefault(() => const Uuid().v4())();
  IntColumn get tmdbId => integer()();
  TextColumn get canonicalTitle => text()();
  IntColumn get releaseYear => integer()();
  TextColumn get format => text().nullable()(); // "dvd", "bluray", or null
  DateTimeColumn get createdAt => dateTime().withDefault(currentDateAndTime)();

  @override
  Set<Column> get primaryKey => {id};
}

// Recognition Audit Logs (historical processing audits)
class RecognitionAuditLogs extends Table {
  TextColumn get id => text().clientDefault(() => const Uuid().v4())();
  DateTimeColumn get createdAt => dateTime().withDefault(currentDateAndTime)();
  TextColumn get purpose => text()(); // "seed" or "shop_check"
  IntColumn get photoBytesSize => integer()();
  TextColumn get modelName => text()();
  TextColumn get geminiStatus => text()();
  IntColumn get spinesReturned => integer()();
  IntColumn get tmdbLookups => integer()();
  IntColumn get durationMs => integer()();

  @override
  Set<Column> get primaryKey => {id};
}

@DriftDatabase(tables: [CatalogueEntries, WantedEntries, RecognitionAuditLogs])
class AppDatabase extends _$AppDatabase {
  AppDatabase() : super(_openConnection());

  @override
  int get schemaVersion => 2;

  @override
  MigrationStrategy get migration {
    return MigrationStrategy(
      onUpgrade: (migrator, from, to) async {
        if (from < 2) {
          await migrator.addColumn(wantedEntries, wantedEntries.format);
        }
      },
    );
  }

  // Bulk transaction for atomic catalog seeding
  Future<void> replaceCatalogue(List<CatalogueEntriesCompanion> newEntries) async {
    await transaction(() async {
      // 1. Wipe current inventory
      await delete(catalogueEntries).go();
      // 2. Insert new catalog list in bulk
      await batch((batch) {
        batch.insertAll(catalogueEntries, newEntries);
      });
    });
  }

  // Append new catalog items with title/format deduplication
  Future<int> appendCatalogue(List<CatalogueEntriesCompanion> newEntries) async {
    return await transaction(() async {
      final existing = await select(catalogueEntries).get();
      final existingKeys = existing.map((r) => '${r.canonicalTitle.trim().toLowerCase()}_${r.format}').toSet();

      int insertedCount = 0;
      await batch((batch) {
        for (var entry in newEntries) {
          final title = entry.canonicalTitle.value;
          final format = entry.format.value;
          final key = '${title.trim().toLowerCase()}_$format';
          
          if (!existingKeys.contains(key)) {
            batch.insert(catalogueEntries, entry);
            insertedCount++;
          }
        }
      });
      return insertedCount;
    });
  }

  // Get all items converted to our domain structures
  Future<List<CatalogueEntriesCompanion>> getAllCatalogueCompanions() async {
    final rows = await select(catalogueEntries).get();
    return rows.map((r) => CatalogueEntriesCompanion.insert(
      id: Value(r.id),
      tmdbId: Value(r.tmdbId),
      canonicalTitle: r.canonicalTitle,
      releaseYear: Value(r.releaseYear),
      format: r.format,
      sourceConfidence: r.sourceConfidence,
      createdAt: Value(r.createdAt),
    )).toList();
  }
}

LazyDatabase _openConnection() {
  return LazyDatabase(() async {
    final dbFolder = await getApplicationDocumentsDirectory();
    final file = File(p.join(dbFolder.path, 'blurays_dedup.db'));
    return NativeDatabase.createInBackground(file);
  });
}
