import 'app_database.dart';
import 'pre_migration_snapshot.dart';

/// Snapshot (when needed) → open Drift → on upgrade failure restore snapshot.
///
/// Returns the opened [AppDatabase]. [upgradeHook] is for tests only.
///
/// SQLite may leave ADD COLUMN changes when a migration throws even if
/// `user_version` stays old; restoring the pre-vN snapshot is the atomic
/// rollback (same path Daniel uses by hand).
///
/// [beforeRestoreForTest] runs after [AppDatabase.close] and before any
/// restore file work (tests assert the handle is closed).
Future<AppDatabase> openAppDatabaseGuarded(
  String dbPath, {
  AppDatabaseUpgradeHook? upgradeHook,
  DateTime? utcNow,
  String? stampOverride,
  bool Function()? forceSnapshotFailForTest,
  bool Function()? forceRestoreFailForTest,
  Future<void> Function(AppDatabase closedDb)? beforeRestoreForTest,
}) async {
  final prep = prepareAppDbFileForOpen(
    dbPath,
    utcNow: utcNow,
    stampOverride: stampOverride,
    forceFailForTest: forceSnapshotFailForTest,
  );
  AppDatabase? db;
  try {
    db = AppDatabase.file(dbPath, upgradeHook: upgradeHook);
    await db.customSelect('SELECT 1').get();
    return db;
  } catch (e) {
    // Always close before touching files — Drift may still hold handles.
    if (db != null) {
      try {
        await db.close();
      } catch (_) {}
      final beforeRestore = beforeRestoreForTest;
      if (beforeRestore != null) {
        await beforeRestore(db);
      }
    }
    if (prep.snapshotPath != null) {
      try {
        restoreAppDbFromPreMigrationSnapshot(
          dbPath: dbPath,
          snapshotPath: prep.snapshotPath!,
          forceFailForTest: forceRestoreFailForTest,
        );
      } catch (restoreError) {
        throw StateError(
          'openAppDatabaseGuarded failed ($e); restore also failed '
          '($restoreError). Snapshot path: ${prep.snapshotPath}',
        );
      }
    }
    rethrow;
  }
}
