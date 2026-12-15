import 'dart:io';
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';
import 'database.dart';
import 'model_config.dart';

/// Generates strictly read-only forensic diagnostics for the local SQLite database
/// and app storage directories without exposing API keys or mutating any data.
class DbDiagnostics {
  /// Collects a plain-text read-only diagnostic report for [database].
  ///
  /// When [appDocsDirOverride] is omitted, resolves the app's documents directory
  /// via [getApplicationDocumentsDirectory].
  static Future<String> collect(
    AppDatabase database, {
    Directory? appDocsDirOverride,
  }) async {
    final buf = StringBuffer();
    buf.writeln('=== BLURAYS DB DIAGNOSTICS (READ-ONLY) ===');
    buf.writeln('collected_at: ${DateTime.now().toUtc().toIso8601String()}');

    try {
      final model = await ModelConfig.getGoogleFastModel();
      buf.writeln('configured_model: $model');
    } catch (e) {
      buf.writeln('configured_model_error: $e');
    }

    // 1. Storage directory inspection (metadata only; never reads file contents)
    buf.writeln('\n--- STORAGE FILES ---');
    try {
      final docsDir = appDocsDirOverride ?? await getApplicationDocumentsDirectory();
      buf.writeln('app_docs_dir: ${docsDir.path}');
      _dumpDirectory(buf, 'app_docs', docsDir);

      final parentDir = docsDir.parent;
      for (final subName in ['databases', 'files', 'shared_prefs']) {
        final subDir = Directory(p.join(parentDir.path, subName));
        if (subDir.existsSync()) {
          _dumpDirectory(buf, subName, subDir);
        }
      }
    } catch (e) {
      buf.writeln('storage_scan_error: $e');
    }

    // 2. SQLite PRAGMA metadata
    buf.writeln('\n--- SQLITE PRAGMAS ---');
    for (final pragma in [
      'user_version',
      'journal_mode',
      'page_count',
      'page_size',
      'freelist_count',
      'integrity_check',
    ]) {
      try {
        final rows = await database.customSelect('PRAGMA $pragma').get();
        final values = rows.map((r) => r.data.values.join(',')).join(' | ');
        buf.writeln('$pragma: $values');
      } catch (e) {
        buf.writeln('$pragma: ERROR ($e)');
      }
    }

    // 3. Tables and row counts
    buf.writeln('\n--- TABLES & ROW COUNTS ---');
    try {
      final tables = await database
          .customSelect(
            "SELECT name FROM sqlite_master WHERE type='table' ORDER BY name",
          )
          .get();
      for (final row in tables) {
        final tableName = row.read<String>('name');
        final escaped = tableName.replaceAll('"', '""');
        try {
          final countRow = await database
              .customSelect('SELECT COUNT(*) AS cnt FROM "$escaped"')
              .getSingle();
          final count = countRow.read<int>('cnt');
          buf.writeln('$tableName: $count rows');
        } catch (e) {
          buf.writeln('$tableName: COUNT ERROR ($e)');
        }
      }
    } catch (e) {
      buf.writeln('tables_error: $e');
    }

    // 4. Wanted timestamps (helps date the DB state)
    buf.writeln('\n--- WANTED TIMESTAMPS ---');
    try {
      final rows = await database
          .customSelect(
            'SELECT MIN(created_at) AS min_ts, MAX(created_at) AS max_ts '
            'FROM wanted_entries',
          )
          .get();
      for (final row in rows) {
        buf.writeln(
          'min_created_at=${_formatSqliteTimestamp(row.data['min_ts'])}, '
          'max_created_at=${_formatSqliteTimestamp(row.data['max_ts'])}',
        );
      }
    } catch (e) {
      buf.writeln('wanted_timestamps_error: $e');
    }

    // 5. Recent recognition audit logs (proves scan history & models used)
    buf.writeln('\n--- RECENT AUDIT LOGS (UP TO 20) ---');
    try {
      final logs = await database
          .customSelect(
            'SELECT created_at, purpose, model_name, gemini_status, '
            'spines_returned, tmdb_lookups '
            'FROM recognition_audit_logs '
            'ORDER BY created_at DESC LIMIT 20',
          )
          .get();
      if (logs.isEmpty) {
        buf.writeln('(none)');
      } else {
        for (final row in logs) {
          final ts = _formatSqliteTimestamp(row.data['created_at']);
          final purpose = row.data['purpose'];
          final model = row.data['model_name'];
          final status = row.data['gemini_status'];
          final spines = row.data['spines_returned'];
          final tmdb = row.data['tmdb_lookups'];
          buf.writeln(
            '$ts | purpose=$purpose | model=$model | status=$status | '
            'spines=$spines | tmdb=$tmdb',
          );
        }
      }
    } catch (e) {
      buf.writeln('audit_logs_error: $e');
    }

    return buf.toString().trimRight();
  }

  static void _dumpDirectory(StringBuffer buf, String label, Directory dir) {
    try {
      final entries = dir.listSync(followLinks: false)
        ..sort((a, b) => a.path.compareTo(b.path));
      if (entries.isEmpty) {
        buf.writeln('[$label] (empty)');
        return;
      }
      buf.writeln('[$label] (${entries.length} entries):');
      for (final entry in entries) {
        final name = p.basename(entry.path);
        final stat = entry.statSync();
        final mtime = stat.modified.toUtc().toIso8601String();
        buf.writeln(
          '  $name | ${stat.type} | ${stat.size} bytes | mtime=$mtime',
        );
      }
    } catch (e) {
      buf.writeln('[$label] list_error: $e');
    }
  }

  static String _formatSqliteTimestamp(Object? raw) {
    if (raw == null) return 'null';
    if (raw is int) {
      final ms = raw > 1000000000000 ? raw : raw * 1000;
      return '${DateTime.fromMillisecondsSinceEpoch(ms, isUtc: true).toIso8601String()} (raw=$raw)';
    }
    return raw.toString();
  }
}
