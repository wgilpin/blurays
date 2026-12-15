import 'dart:io';
import 'dart:typed_data';
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';
import 'database.dart';

/// Metadata describing an on-device automatic SQLite snapshot.
class AutoBackupInfo {
  /// The snapshot file stored inside the app's internal backup directory.
  final File file;

  /// The base filename of the snapshot.
  final String fileName;

  /// Timestamp when the snapshot was created.
  final DateTime createdAt;

  /// Human-readable reason tag extracted from the filename (e.g., `pre_import`).
  final String reason;

  /// File size in bytes.
  final int sizeBytes;

  /// Creates an [AutoBackupInfo] record.
  const AutoBackupInfo({
    required this.file,
    required this.fileName,
    required this.createdAt,
    required this.reason,
    required this.sizeBytes,
  });
}

/// Manages automatic rolling on-device backups of `blurays_dedup.db`.
///
/// Snapshots are saved inside `<app_docs>/db_backups/` before schema migrations
/// and destructive bulk writes, keeping at most [maxSnapshots] recent copies.
class DbBackupManager {
  /// Maximum number of rolling on-device database snapshots retained.
  static const int maxSnapshots = 5;

  /// Subdirectory under the app documents directory storing rolling snapshots.
  static const String backupDirName = 'db_backups';

  /// Reads the SQLite `user_version` pragma (big-endian uint32 at byte offset 60)
  /// directly from [dbFile] without opening a SQLite connection.
  ///
  /// Returns `null` if the file does not exist or is smaller than a SQLite header.
  static int? readSqliteUserVersion(File dbFile) {
    if (!dbFile.existsSync()) return null;
    final length = dbFile.lengthSync();
    if (length < 100) return null;

    RandomAccessFile? raf;
    try {
      raf = dbFile.openSync(mode: FileMode.read);
      final header = raf.readSync(64);
      if (header.length < 64) return null;
      // Verify standard SQLite 3 magic header ("SQLite format 3\0").
      const magic = 'SQLite format 3\x00';
      for (var i = 0; i < magic.length; i++) {
        if (header[i] != magic.codeUnitAt(i)) return null;
      }
      final byteData = ByteData.sublistView(header, 60, 64);
      return byteData.getUint32(0, Endian.big);
    } catch (_) {
      return null;
    } finally {
      raf?.closeSync();
    }
  }

  /// Copies [dbFile] into the rolling backup directory if its on-disk schema
  /// version is strictly older than [targetSchemaVersion].
  ///
  /// Runs synchronously before Drift opens the file so the pre-migration bytes
  /// are preserved intact. Returns the created backup file, or `null` if no
  /// migration backup was needed.
  static File? backupFileBeforeMigrationIfNeeded(
    File dbFile, {
    required int targetSchemaVersion,
    Directory? backupDirOverride,
  }) {
    final currentVersion = readSqliteUserVersion(dbFile);
    if (currentVersion == null || currentVersion >= targetSchemaVersion) {
      return null;
    }

    final backupDir = backupDirOverride ??
        Directory(p.join(dbFile.parent.path, backupDirName));
    if (!backupDir.existsSync()) {
      backupDir.createSync(recursive: true);
    }

    final reason = 'pre_migration_v${currentVersion}_to_v$targetSchemaVersion';
    final destFile = File(p.join(backupDir.path, _buildFileName(reason)));
    dbFile.copySync(destFile.path);
    pruneOldBackupsSync(backupDir);
    return destFile;
  }

  /// Resolves (and creates if needed) the rolling backup directory.
  static Future<Directory> resolveBackupDir({Directory? backupDirOverride}) async {
    final dir = backupDirOverride ??
        Directory(
          p.join((await getApplicationDocumentsDirectory()).path, backupDirName),
        );
    if (!dir.existsSync()) {
      dir.createSync(recursive: true);
    }
    return dir;
  }

  /// Creates a transactionally consistent snapshot of [database] via SQLite
  /// `VACUUM INTO`, then prunes snapshots beyond [maxSnapshots].
  ///
  /// Returns the created [File], or `null` if no backup directory could be
  /// resolved (for example in headless unit tests without path_provider).
  static Future<File?> createSnapshot(
    AppDatabase database, {
    required String reason,
    Directory? backupDirOverride,
  }) async {
    final Directory backupDir;
    try {
      backupDir = await resolveBackupDir(backupDirOverride: backupDirOverride);
    } catch (_) {
      return null;
    }

    final safeReason = reason.replaceAll(RegExp(r'[^a-zA-Z0-9_-]'), '_');
    final destFile = File(p.join(backupDir.path, _buildFileName(safeReason)));
    if (destFile.existsSync()) {
      destFile.deleteSync();
    }

    final escapedPath = destFile.path.replaceAll("'", "''");
    await database.customStatement("VACUUM INTO '$escapedPath'");
    pruneOldBackupsSync(backupDir);
    return destFile;
  }

  /// Lists retained on-device snapshots ordered newest-first.
  static Future<List<AutoBackupInfo>> listSnapshots({
    Directory? backupDirOverride,
  }) async {
    final Directory backupDir;
    try {
      backupDir = await resolveBackupDir(backupDirOverride: backupDirOverride);
    } catch (_) {
      return const [];
    }

    final files = backupDir
        .listSync(followLinks: false)
        .whereType<File>()
        .where((f) => f.path.endsWith('.db'))
        .toList();

    final items = <AutoBackupInfo>[];
    for (final file in files) {
      final stat = file.statSync();
      final name = p.basename(file.path);
      items.add(
        AutoBackupInfo(
          file: file,
          fileName: name,
          createdAt: stat.modified,
          reason: _extractReason(name),
          sizeBytes: stat.size,
        ),
      );
    }

    items.sort((a, b) {
      final cmp = b.fileName.compareTo(a.fileName);
      if (cmp != 0) return cmp;
      return b.createdAt.compareTo(a.createdAt);
    });
    return items;
  }

  /// Prunes `.db` files in [backupDir] beyond [maxSnapshots], deleting oldest first.
  static void pruneOldBackupsSync(
    Directory backupDir, {
    int keep = maxSnapshots,
  }) {
    if (!backupDir.existsSync()) return;
    final files = backupDir
        .listSync(followLinks: false)
        .whereType<File>()
        .where((f) => f.path.endsWith('.db'))
        .toList()
      ..sort((a, b) => p.basename(b.path).compareTo(p.basename(a.path)));

    if (files.length <= keep) return;
    for (final oldFile in files.skip(keep)) {
      try {
        oldFile.deleteSync();
      } catch (_) {
        // Ignore cleanup failures on individual old files.
      }
    }
  }

  static String _buildFileName(String reason) {
    final now = DateTime.now().toUtc();
    String pad2(int n) => n.toString().padLeft(2, '0');
    String pad3(int n) => n.toString().padLeft(3, '0');
    final stamp = '${now.year}${pad2(now.month)}${pad2(now.day)}_'
        '${pad2(now.hour)}${pad2(now.minute)}${pad2(now.second)}_'
        '${pad3(now.millisecond)}';
    return 'blurays_${stamp}_$reason.db';
  }

  static String _extractReason(String fileName) {
    final match = RegExp(r'^blurays_\d{8}_\d{6}_\d{3}_(.+)\.db$').firstMatch(fileName);
    return match?.group(1) ?? 'snapshot';
  }
}
