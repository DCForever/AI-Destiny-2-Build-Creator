import 'app_database.dart';
import 'pre_migration_snapshot.dart';

/// Snapshot (when needed) → open Drift → on upgrade failure restore snapshot.
///
/// Returns the opened [AppDatabase]. [upgradeHook] is for tests only.
///
/// SQLite may leave ADD COLUMN changes when a migration throws even if
/// `user_version` stays old; restoring the pre-vN snapshot is the atomic
/// rollback (same path Daniel uses by hand).
Future<AppDatabase> openAppDatabaseGuarded(
  String dbPath, {
  AppDatabaseUpgradeHook? upgradeHook,
  DateTime? utcNow,
  String? stampOverride,
  bool Function()? forceSnapshotFailForTest,
}) async {
  final prep = prepareAppDbFileForOpen(
    dbPath,
    utcNow: utcNow,
    stampOverride: stampOverride,
    forceFailForTest: forceSnapshotFailForTest,
  );
  try {
    final db = AppDatabase.file(dbPath, upgradeHook: upgradeHook);
    await db.customSelect('SELECT 1').get();
    return db;
  } catch (e) {
    if (prep.snapshotPath != null) {
      restoreAppDbFromPreMigrationSnapshot(
        dbPath: dbPath,
        snapshotPath: prep.snapshotPath!,
      );
    }
    rethrow;
  }
}
