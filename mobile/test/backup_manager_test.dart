import 'dart:io';
import 'dart:typed_data';
import 'package:blurays_dedup/backup_manager.dart';
import 'package:blurays_dedup/database.dart';
import 'package:drift/drift.dart' hide isNotNull, isNull;
import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  group('DbBackupManager & AppDatabase safety', () {
    late Directory tmpDir;
    late Directory backupDir;

    setUp(() {
      tmpDir = Directory.systemTemp.createTempSync('blurays_backup_test_');
      backupDir = Directory('${tmpDir.path}/db_backups');
    });

    tearDown(() {
      if (tmpDir.existsSync()) {
        tmpDir.deleteSync(recursive: true);
      }
    });

    test('readSqliteUserVersion and backupFileBeforeMigrationIfNeeded copy older DBs only', () {
      final dbFile = File('${tmpDir.path}/blurays_dedup.db');
      final header = Uint8List(100);
      const magic = 'SQLite format 3\x00';
      for (var i = 0; i < magic.length; i++) {
        header[i] = magic.codeUnitAt(i);
      }
      ByteData.sublistView(header, 60, 64).setUint32(0, 2, Endian.big);
      dbFile.writeAsBytesSync(header);

      expect(DbBackupManager.readSqliteUserVersion(dbFile), 2);

      final copied = DbBackupManager.backupFileBeforeMigrationIfNeeded(
        dbFile,
        targetSchemaVersion: 3,
        backupDirOverride: backupDir,
      );
      expect(copied, isNotNull);
      expect(copied!.existsSync(), isTrue);
      expect(copied.path, contains('pre_migration_v2_to_v3'));

      // Already at target version -> no backup needed
      final skipped = DbBackupManager.backupFileBeforeMigrationIfNeeded(
        dbFile,
        targetSchemaVersion: 2,
        backupDirOverride: backupDir,
      );
      expect(skipped, isNull);
    });

    test('createSnapshot retains at most 5 rolling backups', () async {
      final dbFile = File('${tmpDir.path}/live.db');
      final database = AppDatabase.forTesting(NativeDatabase(dbFile));
      try {
        for (var i = 0; i < 7; i++) {
          await DbBackupManager.createSnapshot(
            database,
            reason: 'snap_$i',
            backupDirOverride: backupDir,
          );
          await Future<void>.delayed(const Duration(milliseconds: 5));
        }

        final retained = await DbBackupManager.listSnapshots(
          backupDirOverride: backupDir,
        );
        expect(retained.length, DbBackupManager.maxSnapshots);
        expect(retained.first.reason, 'snap_6');
        expect(retained.last.reason, 'snap_2');
      } finally {
        await database.close();
      }
    });

    test('replaceCatalogue saves pre_replace snapshot and restoreFromSnapshotFile recovers data', () async {
      final dbFile = File('${tmpDir.path}/live.db');
      final database = AppDatabase.forTesting(NativeDatabase(dbFile));
      try {
        await database.into(database.catalogueEntries).insert(
          CatalogueEntriesCompanion.insert(
            canonicalTitle: 'Blade Runner',
            releaseYear: const Value(1982),
            format: 'bluray',
            sourceConfidence: 'high',
          ),
        );
        final shop = await database.upsertShopLocation(name: 'Oxfam High St');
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

        // Overwrite catalogue with different item (auto-backups first)
        await database.replaceCatalogue(
          [
            CatalogueEntriesCompanion.insert(
              canonicalTitle: 'Inception',
              format: 'bluray',
              sourceConfidence: 'high',
            ),
          ],
          backupDirOverride: backupDir,
        );

        final snapshots = await DbBackupManager.listSnapshots(
          backupDirOverride: backupDir,
        );
        expect(snapshots, hasLength(1));
        expect(snapshots.first.reason, 'pre_replace');

        final previewCounts = await AppDatabase.inspectSnapshotCounts(snapshots.first.file);
        expect(previewCounts['catalogue'], 1);
        expect(previewCounts['shops'], 1);
        expect(previewCounts['sightings'], 1);

        // Restore from pre_replace snapshot
        final restoredCounts = await database.restoreFromSnapshotFile(
          snapshots.first.file,
          backupDirOverride: backupDir,
        );
        expect(restoredCounts['catalogue'], 1);

        final cat = await database.select(database.catalogueEntries).get();
        expect(cat.map((e) => e.canonicalTitle), ['Blade Runner']);
      } finally {
        await database.close();
      }
    });

    test('importBackupData preserves catalogue when replaceCatalogueData is false and imports shops when provided', () async {
      final dbFile = File('${tmpDir.path}/live.db');
      final database = AppDatabase.forTesting(NativeDatabase(dbFile));
      try {
        await database.into(database.catalogueEntries).insert(
          CatalogueEntriesCompanion.insert(
            canonicalTitle: 'The Matrix',
            format: 'bluray',
            sourceConfidence: 'high',
          ),
        );

        // Import wanted-only with empty catalogue while preserving catalogue
        await database.importBackupData(
          catalogue: const [],
          wanted: [
            WantedEntriesCompanion.insert(
              tmdbId: 281,
              canonicalTitle: 'Strange Days',
              releaseYear: 1995,
            ),
          ],
          shops: [
            ShopLocationsCompanion.insert(
              id: const Value('shop-1'),
              name: 'BHF Books',
            ),
          ],
          sightings: [
            SpottedSightingsCompanion.insert(
              id: const Value('sighting-1'),
              locationId: 'shop-1',
              canonicalTitle: 'Strange Days',
              format: 'dvd',
              confidence: 'high',
            ),
          ],
          replaceCatalogueData: false,
          backupDirOverride: backupDir,
        );

        final cat = await database.select(database.catalogueEntries).get();
        final wanted = await database.select(database.wantedEntries).get();
        final shops = await database.select(database.shopLocations).get();
        final sightings = await database.select(database.spottedSightings).get();

        expect(cat.map((e) => e.canonicalTitle), ['The Matrix']);
        expect(wanted.map((e) => e.canonicalTitle), ['Strange Days']);
        expect(shops.map((s) => s.name), ['BHF Books']);
        expect(sightings.map((s) => s.canonicalTitle), ['Strange Days']);
      } finally {
        await database.close();
      }
    });
  });
}
