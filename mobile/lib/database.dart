import 'dart:io';
import 'package:drift/drift.dart';
import 'package:drift/native.dart';
import 'package:path_provider/path_provider.dart';
import 'package:path/path.dart' as p;
import 'package:uuid/uuid.dart';
import 'backup_manager.dart';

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

/// Database schema definition for visited shop locations.
class ShopLocations extends Table {
  /// Unique identifier generated via UUID.
  TextColumn get id => text().clientDefault(() => const Uuid().v4())();

  /// The human-readable name of the shop (e.g., "Oxfam High St").
  TextColumn get name => text()();

  /// Latitude coordinate, nullable if entered manually without GPS.
  RealColumn get latitude => real().nullable()();

  /// Longitude coordinate, nullable if entered manually without GPS.
  RealColumn get longitude => real().nullable()();

  /// Timestamp indicating when this shop location was first recorded.
  DateTimeColumn get createdAt => dateTime().withDefault(currentDateAndTime)();

  /// Timestamp indicating when this shop was last visited / scanned.
  DateTimeColumn get lastVisitedAt => dateTime().withDefault(currentDateAndTime)();

  @override
  Set<Column> get primaryKey => {id};
}

/// Database schema definition for spotted items and historical shelf sightings.
class SpottedSightings extends Table {
  /// Unique identifier generated via UUID.
  TextColumn get id => text().clientDefault(() => const Uuid().v4())();

  /// Foreign key referencing [ShopLocations.id].
  TextColumn get locationId => text().references(ShopLocations, #id)();

  /// The TMDB unique identifier, nullable if resolved title is not found.
  IntColumn get tmdbId => integer().nullable()();

  /// The canonical film title.
  TextColumn get canonicalTitle => text()();

  /// The release year of the film.
  IntColumn get releaseYear => integer().nullable()();

  /// The format ("bluray" or "dvd").
  TextColumn get format => text()();

  /// Read quality confidence rating ("high", "medium", "low").
  TextColumn get confidence => text()();

  /// Sighting lifecycle status: "active", "cleared", or "bought".
  TextColumn get status => text().withDefault(const Constant('active'))();

  /// Timestamp when this item was last spotted on the shelf.
  DateTimeColumn get spottedAt => dateTime().withDefault(currentDateAndTime)();

  /// Timestamp when this sighting was first logged.
  DateTimeColumn get createdAt => dateTime().withDefault(currentDateAndTime)();

  @override
  Set<Column> get primaryKey => {id};
}

/// The local Drift SQLite database manager storing catalogue items, wishlist entries, shop locations, and sightings.
@DriftDatabase(tables: [
  CatalogueEntries,
  WantedEntries,
  RecognitionAuditLogs,
  ShopLocations,
  SpottedSightings,
])
class AppDatabase extends _$AppDatabase {
  /// Initializes a new [AppDatabase] utilizing native storage files.
  AppDatabase() : super(_openConnection());

  /// Initializes a new [AppDatabase] for unit testing with a custom [QueryExecutor].
  AppDatabase.forTesting(super.executor);

  /// Current SQLite schema version for [AppDatabase].
  static const int currentSchemaVersion = 3;

  @override
  int get schemaVersion => currentSchemaVersion;

  @override
  MigrationStrategy get migration {
    return MigrationStrategy(
      onCreate: (m) async {
        await m.createAll();
      },
      onUpgrade: (migrator, from, to) async {
        if (from < 2) {
          await migrator.addColumn(wantedEntries, wantedEntries.format);
        }
        if (from < 3) {
          await migrator.createTable(shopLocations);
          await migrator.createTable(spottedSightings);
        }
      },
    );
  }

  /// Wipes the current catalogue inventory and replaces it atomically with [newEntries].
  ///
  /// When [createBackup] is `true`, saves a rolling on-device snapshot before
  /// modifying `catalogue_entries`.
  Future<void> replaceCatalogue(
    List<CatalogueEntriesCompanion> newEntries, {
    bool createBackup = true,
    Directory? backupDirOverride,
  }) async {
    if (createBackup) {
      await DbBackupManager.createSnapshot(
        this,
        reason: 'pre_replace',
        backupDirOverride: backupDirOverride,
      );
    }
    await transaction(() async {
      await delete(catalogueEntries).go();
      await batch((batch) {
        batch.insertAll(catalogueEntries, newEntries);
      });
    });
  }

  /// Atomically imports backup collections into the database after creating an
  /// automatic rolling snapshot.
  ///
  /// When [replaceCatalogueData] is `false`, existing `catalogue_entries` are
  /// preserved untouched. When [shops] and [sightings] are non-null, replaces
  /// `shop_locations` and `spotted_sightings` in foreign-key-safe order; when
  /// omitted (older JSON backups), existing shop history is preserved.
  Future<void> importBackupData({
    required List<CatalogueEntriesCompanion> catalogue,
    required List<WantedEntriesCompanion> wanted,
    List<ShopLocationsCompanion>? shops,
    List<SpottedSightingsCompanion>? sightings,
    bool replaceCatalogueData = true,
    bool createBackup = true,
    Directory? backupDirOverride,
  }) async {
    if (createBackup) {
      await DbBackupManager.createSnapshot(
        this,
        reason: 'pre_import',
        backupDirOverride: backupDirOverride,
      );
    }

    await transaction(() async {
      if (replaceCatalogueData) {
        await delete(catalogueEntries).go();
        if (catalogue.isNotEmpty) {
          await batch((b) => b.insertAll(catalogueEntries, catalogue));
        }
      }

      await delete(wantedEntries).go();
      if (wanted.isNotEmpty) {
        await batch((b) => b.insertAll(wantedEntries, wanted));
      }

      if (shops != null || sightings != null) {
        await delete(spottedSightings).go();
        await delete(shopLocations).go();
        if (shops != null && shops.isNotEmpty) {
          await batch((b) => b.insertAll(shopLocations, shops));
        }
        if (sightings != null && sightings.isNotEmpty) {
          await batch((b) => b.insertAll(spottedSightings, sightings));
        }
      }
    });
  }

  /// Reads row counts from a SQLite snapshot [snapshotFile] for previewing a restore.
  static Future<Map<String, int>> inspectSnapshotCounts(File snapshotFile) async {
    final prevWarn = driftRuntimeOptions.dontWarnAboutMultipleDatabases;
    driftRuntimeOptions.dontWarnAboutMultipleDatabases = true;
    final snapshotDb = AppDatabase.forTesting(NativeDatabase(snapshotFile));
    driftRuntimeOptions.dontWarnAboutMultipleDatabases = prevWarn;
    try {
      final cat = (await snapshotDb.select(snapshotDb.catalogueEntries).get()).length;
      final wanted = (await snapshotDb.select(snapshotDb.wantedEntries).get()).length;
      final shops = (await snapshotDb.select(snapshotDb.shopLocations).get()).length;
      final sightings = (await snapshotDb.select(snapshotDb.spottedSightings).get()).length;
      return {
        'catalogue': cat,
        'wanted': wanted,
        'shops': shops,
        'sightings': sightings,
      };
    } finally {
      await snapshotDb.close();
    }
  }

  /// Restores all tables from an on-device SQLite [snapshotFile] into this live
  /// database inside a single transaction, saving a `pre_restore` snapshot first.
  Future<Map<String, int>> restoreFromSnapshotFile(
    File snapshotFile, {
    bool createBackup = true,
    Directory? backupDirOverride,
  }) async {
    final prevWarn = driftRuntimeOptions.dontWarnAboutMultipleDatabases;
    driftRuntimeOptions.dontWarnAboutMultipleDatabases = true;
    final snapshotDb = AppDatabase.forTesting(NativeDatabase(snapshotFile));
    driftRuntimeOptions.dontWarnAboutMultipleDatabases = prevWarn;
    final List<CatalogueEntry> catRows;
    final List<WantedEntry> wantedRows;
    final List<ShopLocation> shopRows;
    final List<SpottedSighting> sightingRows;
    final List<RecognitionAuditLog> auditRows;

    try {
      catRows = await snapshotDb.select(snapshotDb.catalogueEntries).get();
      wantedRows = await snapshotDb.select(snapshotDb.wantedEntries).get();
      shopRows = await snapshotDb.select(snapshotDb.shopLocations).get();
      sightingRows = await snapshotDb.select(snapshotDb.spottedSightings).get();
      auditRows = await snapshotDb.select(snapshotDb.recognitionAuditLogs).get();
    } finally {
      await snapshotDb.close();
    }

    if (createBackup) {
      await DbBackupManager.createSnapshot(
        this,
        reason: 'pre_restore',
        backupDirOverride: backupDirOverride,
      );
    }

    await transaction(() async {
      await delete(spottedSightings).go();
      await delete(shopLocations).go();
      await delete(catalogueEntries).go();
      await delete(wantedEntries).go();
      await delete(recognitionAuditLogs).go();

      if (catRows.isNotEmpty) {
        await batch((b) => b.insertAll(catalogueEntries, catRows));
      }
      if (wantedRows.isNotEmpty) {
        await batch((b) => b.insertAll(wantedEntries, wantedRows));
      }
      if (shopRows.isNotEmpty) {
        await batch((b) => b.insertAll(shopLocations, shopRows));
      }
      if (sightingRows.isNotEmpty) {
        await batch((b) => b.insertAll(spottedSightings, sightingRows));
      }
      if (auditRows.isNotEmpty) {
        await batch((b) => b.insertAll(recognitionAuditLogs, auditRows));
      }
    });

    return {
      'catalogue': catRows.length,
      'wanted': wantedRows.length,
      'shops': shopRows.length,
      'sightings': sightingRows.length,
    };
  }

  /// Appends [newEntries] to the catalogue, filtering out duplicate title+format keys.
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

  /// Creates or updates a [ShopLocation], updating [lastVisitedAt] to current timestamp.
  Future<ShopLocation> upsertShopLocation({
    required String name,
    double? latitude,
    double? longitude,
    String? existingId,
  }) async {
    return await transaction(() async {
      final now = DateTime.now();
      if (existingId != null) {
        final existing = await (select(shopLocations)..where((s) => s.id.equals(existingId))).getSingleOrNull();
        if (existing != null) {
          await (update(shopLocations)..where((s) => s.id.equals(existingId))).write(
            ShopLocationsCompanion(
              name: Value(name),
              latitude: latitude != null ? Value(latitude) : const Value.absent(),
              longitude: longitude != null ? Value(longitude) : const Value.absent(),
              lastVisitedAt: Value(now),
            ),
          );
          return (await (select(shopLocations)..where((s) => s.id.equals(existingId))).getSingle());
        }
      }

      // Check if a shop with the exact same name already exists
      final matchByName = await (select(shopLocations)..where((s) => s.name.equals(name))).getSingleOrNull();
      if (matchByName != null) {
        await (update(shopLocations)..where((s) => s.id.equals(matchByName.id))).write(
          ShopLocationsCompanion(
            latitude: latitude != null ? Value(latitude) : Value(matchByName.latitude),
            longitude: longitude != null ? Value(longitude) : Value(matchByName.longitude),
            lastVisitedAt: Value(now),
          ),
        );
        return (await (select(shopLocations)..where((s) => s.id.equals(matchByName.id))).getSingle());
      }

      final newId = existingId ?? const Uuid().v4();
      final row = ShopLocationsCompanion.insert(
        id: Value(newId),
        name: name,
        latitude: Value(latitude),
        longitude: Value(longitude),
        createdAt: Value(now),
        lastVisitedAt: Value(now),
      );
      await into(shopLocations).insert(row);
      return (await (select(shopLocations)..where((s) => s.id.equals(newId))).getSingle());
    });
  }

  /// Fetches all saved shop locations ordered by recency of visit and name.
  Future<List<ShopLocation>> getAllShopLocations() async {
    return (select(shopLocations)..orderBy([(s) => OrderingTerm.desc(s.lastVisitedAt), (s) => OrderingTerm.asc(s.name)])).get();
  }

  /// Finds a specific shop location by its UUID [id].
  Future<ShopLocation?> getShopLocationById(String id) async {
    return (select(shopLocations)..where((s) => s.id.equals(id))).getSingleOrNull();
  }

  /// Records newly scanned or rescanned [sightings] for a specific [locationId].
  ///
  /// Merges existing active sightings for the same title and format by refreshing [spottedAt].
  Future<void> recordSightings({
    required String locationId,
    required List<SpottedSightingsCompanion> sightings,
  }) async {
    await transaction(() async {
      final now = DateTime.now();

      // Update shop's last visited timestamp
      await (update(shopLocations)..where((s) => s.id.equals(locationId))).write(
        ShopLocationsCompanion(lastVisitedAt: Value(now)),
      );

      final existingActive = await (select(spottedSightings)
        ..where((s) => s.locationId.equals(locationId) & s.status.equals('active'))).get();

      final existingByKey = {
        for (var s in existingActive)
          '${s.canonicalTitle.trim().toLowerCase()}_${s.format}': s
      };

      for (var s in sightings) {
        final title = s.canonicalTitle.value;
        final format = s.format.value;
        final key = '${title.trim().toLowerCase()}_$format';

        final existing = existingByKey[key];
        if (existing != null) {
          // Update spotted timestamp
          await (update(spottedSightings)..where((row) => row.id.equals(existing.id))).write(
            SpottedSightingsCompanion(
              spottedAt: Value(now),
              confidence: s.confidence,
              tmdbId: s.tmdbId,
              releaseYear: s.releaseYear,
              status: const Value('active'),
            ),
          );
        } else {
          final toInsert = s.copyWith(
            locationId: Value(locationId),
            status: const Value('active'),
            spottedAt: Value(now),
            createdAt: Value(now),
          );
          await into(spottedSightings).insert(toInsert);
        }
      }
    });
  }

  /// Fetches all active sightings for a specific [locationId] ordered by [spottedAt] descending.
  Future<List<SpottedSighting>> getActiveSightingsForShop(String locationId) async {
    return (select(spottedSightings)
      ..where((s) => s.locationId.equals(locationId) & s.status.equals('active'))
      ..orderBy([(s) => OrderingTerm.desc(s.spottedAt), (s) => OrderingTerm.asc(s.canonicalTitle)])
    ).get();
  }

  /// Fetches all active sightings across all shops matching a given [canonicalTitle] or [tmdbId].
  Future<List<SpottedSighting>> getActiveSightingsForTitle({
    required String canonicalTitle,
    int? tmdbId,
  }) async {
    final normTitle = canonicalTitle.trim().toLowerCase();
    final allActive = await (select(spottedSightings)..where((s) => s.status.equals('active'))).get();

    return allActive.where((s) {
      if (tmdbId != null && s.tmdbId != null && s.tmdbId == tmdbId) return true;
      return s.canonicalTitle.trim().toLowerCase() == normTitle;
    }).toList();
  }

  /// Marks a sighting as cleared ("Gone"), removing it from the active inventory.
  Future<void> clearSighting(String sightingId) async {
    await (update(spottedSightings)..where((s) => s.id.equals(sightingId))).write(
      const SpottedSightingsCompanion(status: Value('cleared')),
    );
  }

  /// Marks a sighting as "Bought", atomically adding it to [catalogueEntries],
  /// removing matching rows from [wantedEntries], and setting sighting status to 'bought'.
  Future<void> markSightingBought({
    required String sightingId,
    required String canonicalTitle,
    required String format,
    int? tmdbId,
    int? releaseYear,
  }) async {
    await transaction(() async {
      final now = DateTime.now();

      // 1. Add to catalogue
      final existingCatalogue = await (select(catalogueEntries)
        ..where((c) => c.canonicalTitle.equals(canonicalTitle) & c.format.equals(format))).get();

      if (existingCatalogue.isEmpty) {
        await into(catalogueEntries).insert(
          CatalogueEntriesCompanion.insert(
            canonicalTitle: canonicalTitle,
            format: format,
            sourceConfidence: 'high',
            tmdbId: Value(tmdbId),
            releaseYear: Value(releaseYear),
            createdAt: Value(now),
          ),
        );
      }

      // 2. Remove from wantedEntries if present
      final norm = canonicalTitle.trim().toLowerCase();
      final allWanted = await select(wantedEntries).get();
      for (var w in allWanted) {
        final matchTmdb = (tmdbId != null && w.tmdbId == tmdbId);
        final matchTitle = w.canonicalTitle.trim().toLowerCase() == norm;
        if (matchTmdb || matchTitle) {
          if (w.format == null || w.format!.isEmpty || w.format == format) {
            await (delete(wantedEntries)..where((row) => row.id.equals(w.id))).go();
          }
        }
      }

      // 3. Mark sighting as bought
      await (update(spottedSightings)..where((s) => s.id.equals(sightingId))).write(
        const SpottedSightingsCompanion(status: Value('bought')),
      );
    });
  }
}

LazyDatabase _openConnection() {
  return LazyDatabase(() async {
    final dbFolder = await getApplicationDocumentsDirectory();
    final file = File(p.join(dbFolder.path, 'blurays_dedup.db'));
    try {
      DbBackupManager.backupFileBeforeMigrationIfNeeded(
        file,
        targetSchemaVersion: AppDatabase.currentSchemaVersion,
      );
    } catch (_) {
      // Never block opening the database if pre-migration snapshot fails.
    }
    return NativeDatabase.createInBackground(file);
  });
}
