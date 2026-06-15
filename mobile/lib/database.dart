import 'dart:io';
import 'package:drift/drift.dart';
import 'package:drift/native.dart';
import 'package:path_provider/path_provider.dart';
import 'package:path/path.dart' as p;
import 'package:uuid/uuid.dart';

part 'database.g.dart';

/// Database schema definition for catalogue entries (owned items).
class CatalogueEntries extends Table {
  /// Unique identifier generated via UUID.
  TextColumn get id => text().clientDefault(() => const Uuid().v4())();

  /// The TMDB unique identifier, nullable if resolved title is not found.
  IntColumn get tmdbId => integer().nullable()();

  /// The resolved canonical film title.
  TextColumn get canonicalTitle => text()();

  /// The release year of the film.
  IntColumn get releaseYear => integer().nullable()();

  /// The format quality guess ("dvd" or "bluray").
  TextColumn get format => text()();

  /// Read quality confidence rating score ("high", "medium", or "low").
  TextColumn get sourceConfidence => text()();

  /// Timestamp indicating when this entry was created.
  DateTimeColumn get createdAt => dateTime().withDefault(currentDateAndTime)();

  @override
  Set<Column> get primaryKey => {id};
}

/// Database schema definition for wanted entries (wishlist items).
class WantedEntries extends Table {
  /// Unique identifier generated via UUID.
  TextColumn get id => text().clientDefault(() => const Uuid().v4())();

  /// The TMDB movie identifier.
  IntColumn get tmdbId => integer()();

  /// The resolved canonical movie title.
  TextColumn get canonicalTitle => text()();

  /// The release year of the movie.
  IntColumn get releaseYear => integer()();

  /// The format constraint restriction if selected ("dvd", "bluray", or null for any).
  TextColumn get format => text().nullable()();

  /// Timestamp indicating when this entry was created.
  DateTimeColumn get createdAt => dateTime().withDefault(currentDateAndTime)();

  @override
  Set<Column> get primaryKey => {id};
}

/// Database schema definition for recognition audit log history.
class RecognitionAuditLogs extends Table {
  /// Unique identifier generated via UUID.
  TextColumn get id => text().clientDefault(() => const Uuid().v4())();

  /// Timestamp indicating when the shelf check audit was run.
  DateTimeColumn get createdAt => dateTime().withDefault(currentDateAndTime)();

  /// The type of camera processing run ("seed" or "shop_check").
  TextColumn get purpose => text()();

  /// The raw file size of the photo image in bytes.
  IntColumn get photoBytesSize => integer()();

  /// The name of the AI vision model used.
  TextColumn get modelName => text()();

  /// The response status details returned by the Gemini API.
  TextColumn get geminiStatus => text()();

  /// The count of case spines extracted in this check.
  IntColumn get spinesReturned => integer()();

  /// The count of TMDB search lookups executed.
  IntColumn get tmdbLookups => integer()();

  /// The execution duration in milliseconds.
  IntColumn get durationMs => integer()();

  @override
  Set<Column> get primaryKey => {id};
}

/// The local Drift SQLite database manager storing catalogue items, wishlist entries, and audits.
@DriftDatabase(tables: [CatalogueEntries, WantedEntries, RecognitionAuditLogs])
class AppDatabase extends _$AppDatabase {
  /// Initializes a new [AppDatabase] utilizing native storage files.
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

  /// Wipes the current catalogue inventory and replaces it atomically with [newEntries].
  Future<void> replaceCatalogue(List<CatalogueEntriesCompanion> newEntries) async {
    await transaction(() async {
      await delete(catalogueEntries).go();
      await batch((batch) {
        batch.insertAll(catalogueEntries, newEntries);
      });
    });
  }

  /// Appends [newEntries] to the catalogue, filtering out duplicate title+format keys.
  ///
  /// Returns the number of new entries successfully inserted.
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

  /// Fetches all catalogue rows mapped to drift [CatalogueEntriesCompanion] instances.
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
