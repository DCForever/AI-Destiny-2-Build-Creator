import 'package:drift/drift.dart';
import 'package:path/path.dart' as p;

import 'connection/open.dart';
import 'ensure_upgrades.dart';
import 'migration_version_table.dart';
import 'tables.dart';

part 'app_database.g.dart';

/// Optional hooks for migration tests (e.g. force failure mid-upgrade).
typedef AppDatabaseUpgradeHook = Future<void> Function({
  required int from,
  required int to,
  required String phase,
});

/// Drift database for multiplatform app data.
///
/// schemaVersion **[driftSchemaVersionCurrent]** (2) = builds.origin /
/// auto-backup metadata + [AppMeta]. v1 greenfield create-all (DART-013);
/// ensure* heals still run on open (DART-014).
///
/// **Opening file DBs that need v1→v2:** call [prepareAppDbFileForOpen] first
/// (pre-migration snapshot). Snapshot failure must abort before constructing
/// [AppDatabase.file].
///
/// **Opening:**
/// - Native: [AppDatabase.memory] / [AppDatabase.file] / [AppDatabase.inDirectory]
/// - Web (DART-043): construct with executor from `WasmDatabase.open` — do not
///   import `package:drift/native.dart` from web entrypoints.
@DriftDatabase(
  tables: [
    Users,
    InventoryItems,
    InventorySyncMeta,
    Loadouts,
    Sets,
    SetTags,
    SetItems,
    Synergies,
    SynergyLinks,
    Builds,
    BuildTags,
    BuildVariants,
    BuildSynergyTypes,
    VariantSetAttachments,
    WeaponRollTargets,
    WeaponRollTargetActive,
    CatalogFilterCollections,
    AppMeta,
  ],
)
class AppDatabase extends _$AppDatabase {
  AppDatabase(
    super.e, {
    this.upgradeHook,
  });

  /// Invoked during [onUpgrade] phases for tests (`before`, `after_columns`,
  /// `after_meta`, `after_all`). Throw to abort; Drift rolls back the
  /// migration transaction so [schemaVersion] stays at [from].
  final AppDatabaseUpgradeHook? upgradeHook;

  /// In-memory DB for unit tests (native / VM only).
  factory AppDatabase.memory({AppDatabaseUpgradeHook? upgradeHook}) =>
      AppDatabase(openMemoryExecutor(), upgradeHook: upgradeHook);

  /// File-backed DB at [path] (e.g. [StorageRoot.appDbPath] from destiny2_storage).
  ///
  /// Creates parent directories if missing. Does not depend on path_provider.
  /// Not available on web — use WasmDatabase + [AppDatabase.new].
  ///
  /// Callers upgrading an existing file MUST run [prepareAppDbFileForOpen]
  /// before this factory so a pre-vN snapshot exists.
  factory AppDatabase.file(
    String path, {
    AppDatabaseUpgradeHook? upgradeHook,
  }) =>
      AppDatabase(openFileExecutor(path), upgradeHook: upgradeHook);

  /// Convenience: join [baseDir] with `app.db` (same segment as StorageRoot).
  factory AppDatabase.inDirectory(
    String baseDir, {
    AppDatabaseUpgradeHook? upgradeHook,
  }) {
    return AppDatabase.file(
      p.join(baseDir, 'app.db'),
      upgradeHook: upgradeHook,
    );
  }

  @override
  int get schemaVersion => driftSchemaVersionCurrent;

  @override
  MigrationStrategy get migration => MigrationStrategy(
        onCreate: (Migrator m) async {
          await m.createAll();
        },
        onUpgrade: (Migrator m, int from, int to) async {
          // Older app binary opening a newer DB must refuse — never rewrite
          // user_version downward or run partial "downgrade" paths (Drift
          // would otherwise call onUpgrade(from > to) then set user_version=to).
          if (from > to) {
            throw StateError(
              'Refuse opening app.db schemaVersion $from with app '
              'schemaVersion $to (upgrade required; will not corrupt)',
            );
          }
          final hook = upgradeHook;
          if (hook != null) {
            await hook(from: from, to: to, phase: 'before');
          }
          if (from < 2) {
            await m.addColumn(builds, builds.origin);
            await m.addColumn(builds, builds.backupId);
            await m.addColumn(builds, builds.backupCreatedAt);
            await m.addColumn(builds, builds.sourceCharacterId);
            await m.addColumn(builds, builds.wornLoadoutJson);
            await m.addColumn(builds, builds.originalBackupName);
            await m.addColumn(builds, builds.notes);
            if (hook != null) {
              await hook(from: from, to: to, phase: 'after_columns');
            }
            await m.createTable(appMeta);
            await customStatement(
              'CREATE UNIQUE INDEX IF NOT EXISTS idx_builds_backup_id '
              'ON builds (backup_id)',
            );
            if (hook != null) {
              await hook(from: from, to: to, phase: 'after_meta');
            }
          }
          if (hook != null) {
            await hook(from: from, to: to, phase: 'after_all');
          }
        },
        beforeOpen: (details) async {
          // Product client.ts: foreign_keys = ON
          await customStatement('PRAGMA foreign_keys = ON');
          // Product runMigrations always runs ensure* after CREATE IF NOT EXISTS.
          await applyEnsureUpgrades(DriftEnsureUpgradeExecutor(this));
        },
      );

  /// Table names present in sqlite_master (type=table, non-internal).
  Future<List<String>> listUserTableNames() async {
    final rows = await customSelect(
      "SELECT name FROM sqlite_master WHERE type = 'table' AND name NOT LIKE 'sqlite_%' ORDER BY name",
      readsFrom: {},
    ).get();
    return rows.map((r) => r.read<String>('name')).toList();
  }

  /// Index names for [table] via PRAGMA index_list.
  Future<List<String>> listIndexNames(String table) async {
    final rows = await customSelect(
      'PRAGMA index_list($table)',
      readsFrom: {},
    ).get();
    return rows.map((r) => r.read<String>('name')).toList();
  }
}
