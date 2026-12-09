import '../app_database.dart';
import '../migration_version_table.dart';

/// Read a meta value, or null when missing.
Future<String?> getAppMeta(AppDatabase db, String key) async {
  final row = await (db.select(db.appMeta)..where((t) => t.key.equals(key)))
      .getSingleOrNull();
  return row?.value;
}

/// Upsert a meta key/value.
Future<void> setAppMeta(AppDatabase db, String key, String value) {
  return db.into(db.appMeta).insertOnConflictUpdate(
        AppMetaCompanion.insert(key: key, value: value),
      );
}

/// Delete a meta key (no-op when missing).
Future<void> deleteAppMeta(AppDatabase db, String key) {
  return (db.delete(db.appMeta)..where((t) => t.key.equals(key))).go();
}

Future<bool> isCharacterBackupsImportDone(AppDatabase db) async {
  final v = await getAppMeta(db, kMetaCharacterBackupsImportDone);
  return v == '1';
}

Future<void> markCharacterBackupsImportDone(AppDatabase db) {
  return setAppMeta(db, kMetaCharacterBackupsImportDone, '1');
}

Future<String?> getCharacterBackupsImportAttention(AppDatabase db) {
  return getAppMeta(db, kMetaCharacterBackupsImportAttention);
}

Future<void> setCharacterBackupsImportAttention(AppDatabase db, String message) {
  return setAppMeta(db, kMetaCharacterBackupsImportAttention, message);
}

Future<void> clearCharacterBackupsImportAttention(AppDatabase db) {
  return deleteAppMeta(db, kMetaCharacterBackupsImportAttention);
}

/// Banner enabled preference (default ON when missing).
Future<bool> isAutoBackupCleanupBannerEnabled(AppDatabase db) async {
  final v = await getAppMeta(db, kMetaAutoBackupBannerEnabled);
  if (v == null) return true;
  return v != '0';
}

Future<void> setAutoBackupCleanupBannerEnabled(AppDatabase db, bool enabled) {
  return setAppMeta(
    db,
    kMetaAutoBackupBannerEnabled,
    enabled ? '1' : '0',
  );
}

Future<DateTime?> getAutoBackupBannerLastShown(AppDatabase db) async {
  final raw = await getAppMeta(db, kMetaAutoBackupBannerLastShown);
  if (raw == null || raw.trim().isEmpty) return null;
  return DateTime.tryParse(raw)?.toUtc();
}

Future<void> setAutoBackupBannerLastShown(AppDatabase db, DateTime utc) {
  return setAppMeta(
    db,
    kMetaAutoBackupBannerLastShown,
    utc.toUtc().toIso8601String(),
  );
}

/// Whether the weekly cleanup banner should show now.
///
/// Requires: toggle ON, ≥1 untouched auto-backup, and either never shown or
/// last shown ≥ [minInterval] ago (default 7 days).
Future<bool> shouldShowAutoBackupCleanupBanner(
  AppDatabase db, {
  required int untouchedCount,
  DateTime? nowUtc,
  Duration minInterval = const Duration(days: 7),
}) async {
  if (untouchedCount < 1) return false;
  if (!await isAutoBackupCleanupBannerEnabled(db)) return false;
  final last = await getAutoBackupBannerLastShown(db);
  if (last == null) return true;
  final now = (nowUtc ?? DateTime.now()).toUtc();
  return !now.isBefore(last.add(minInterval));
}
