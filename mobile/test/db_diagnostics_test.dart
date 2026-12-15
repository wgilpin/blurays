import 'dart:io';
import 'package:blurays_dedup/database.dart';
import 'package:blurays_dedup/db_diagnostics.dart';
import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('DbDiagnostics collects table counts, pragmas, audit logs, and files', () async {
    final tmpDir = Directory.systemTemp.createTempSync('blurays_diag_test_');
    final dbFile = File('${tmpDir.path}/blurays_dedup.db');
    final database = AppDatabase.forTesting(NativeDatabase(dbFile));

    try {
      await database.into(database.wantedEntries).insert(
        WantedEntriesCompanion.insert(
          tmdbId: 603,
          canonicalTitle: 'The Matrix',
          releaseYear: 1999,
        ),
      );
      await database.into(database.recognitionAuditLogs).insert(
        RecognitionAuditLogsCompanion.insert(
          purpose: 'shop_check',
          photoBytesSize: 12345,
          modelName: 'test-model',
          geminiStatus: 'OK',
          spinesReturned: 4,
          tmdbLookups: 3,
          durationMs: 100,
        ),
      );

      final report = await DbDiagnostics.collect(
        database,
        appDocsDirOverride: tmpDir,
      );

      expect(report, contains('user_version: 3'));
      expect(report, contains('catalogue_entries: 0 rows'));
      expect(report, contains('wanted_entries: 1 rows'));
      expect(report, contains('recognition_audit_logs: 1 rows'));
      expect(report, contains('shop_locations: 0 rows'));
      expect(report, contains('purpose=shop_check | model=test-model'));
      expect(report, contains('blurays_dedup.db'));
    } finally {
      await database.close();
      tmpDir.deleteSync(recursive: true);
    }
  });
}
