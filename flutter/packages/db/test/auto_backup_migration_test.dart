import 'dart:io';

import 'package:destiny2_db/destiny2_db.dart';
import 'package:drift/drift.dart' show Value;
import 'package:drift/native.dart';
import 'package:path/path.dart' as p;
import 'package:sqlite3/sqlite3.dart';
import 'package:test/test.dart';

/// Minimal v1 schema (pre-auto-backup) for migration fixtures.
void _createV1Schema(Database raw) {
  raw.execute('PRAGMA foreign_keys = ON');
  raw.execute('''
CREATE TABLE users (
  id INTEGER PRIMARY KEY AUTOINCREMENT,
  bungie_membership_id TEXT NOT NULL UNIQUE,
  membership_type INTEGER NOT NULL,
  display_name TEXT NOT NULL DEFAULT '',
  last_sync_at TEXT
);
CREATE TABLE builds (
  id TEXT NOT NULL PRIMARY KEY,
  user_id INTEGER NOT NULL REFERENCES users(id) ON DELETE CASCADE,
  name TEXT NOT NULL,
  class_name TEXT NOT NULL,
  subclass TEXT NOT NULL,
  exotic_armor_hash INTEGER,
  exotic_armor_name TEXT,
  exotic_weapon_hash INTEGER,
  exotic_weapon_name TEXT,
  pinned_super TEXT,
  soft_stat_targets TEXT,
  created_at TEXT NOT NULL,
  updated_at TEXT NOT NULL
);
CREATE TABLE build_tags (
  build_id TEXT NOT NULL REFERENCES builds(id) ON DELETE CASCADE,
  tag_id TEXT NOT NULL,
  UNIQUE(build_id, tag_id)
);
CREATE TABLE build_variants (
  id TEXT NOT NULL PRIMARY KEY,
  build_id TEXT NOT NULL REFERENCES builds(id) ON DELETE CASCADE,
  name TEXT NOT NULL,
  is_default INTEGER NOT NULL DEFAULT 0,
  exotic_weapon_hash INTEGER,
  exotic_weapon_name TEXT,
  artifact_hash INTEGER,
  artifact_name TEXT,
  artifact_config TEXT NOT NULL DEFAULT '[]',
  subclass_kit TEXT NOT NULL DEFAULT '{}',
  notes TEXT,
  created_at TEXT NOT NULL,
  updated_at TEXT NOT NULL
);
CREATE TABLE build_synergy_types (
  build_id TEXT NOT NULL REFERENCES builds(id) ON DELETE CASCADE,
  type TEXT NOT NULL,
  sub_type TEXT,
  attached_at TEXT NOT NULL,
  UNIQUE(build_id, type, sub_type)
);
''');
  raw.execute('PRAGMA user_version = 1');
}

/// Seed a v1 fixture with committed rows; keeps [writer] open in WAL mode.
///
/// Caller must leave [writer] open until after the WAL-exists assert.
Database _openV1WalWriter(String dbPath) {
  final raw = sqlite3.open(dbPath);
  _createV1Schema(raw);
  raw.execute('PRAGMA journal_mode = WAL');
  raw.execute('PRAGMA wal_autocheckpoint = 0');
  return raw;
}

void _expectPragmaUserVersion(Database raw, int want) {
  expect(raw.select('PRAGMA user_version').first['user_version'], want);
}

void _expectFileUserVersion(String dbPath, int want) {
  expect(readSqliteUserVersion(dbPath), want);
}

void _expectDriftUserVersion(int actual, int want) {
  expect(actual, want);
}

List<Map<String, Object?>> _selectMaps(Database raw, String sql) {
  return raw
      .select(sql)
      .map((r) => Map<String, Object?>.from(r))
      .toList();
}

Future<List<Map<String, Object?>>> _queryMaps(
  AppDatabase db,
  String sql,
) async {
  final rows = await db.customSelect(sql, readsFrom: {}).get();
  return [
    for (final r in rows)
      {
        for (final key in r.data.keys) key: r.data[key],
      },
  ];
}

/// Child rows that do not belong to [buildId] (for cleanup isolation asserts).
Future<
    ({
      List<Map<String, Object?>> tags,
      List<Map<String, Object?>> variants,
      List<Map<String, Object?>> synergies,
      List<Map<String, Object?>> attachments,
    })> _childRowsExcludingBuild(AppDatabase db, String buildId) async {
  final tags = await _queryMaps(
    db,
    "SELECT build_id, tag_id FROM build_tags "
    "WHERE build_id != '$buildId' ORDER BY build_id, tag_id",
  );
  final variants = await _queryMaps(
    db,
    "SELECT id, build_id, name, notes FROM build_variants "
    "WHERE build_id != '$buildId' ORDER BY id",
  );
  final synergies = await _queryMaps(
    db,
    "SELECT build_id, type, sub_type FROM build_synergy_types "
    "WHERE build_id != '$buildId' ORDER BY build_id, type, sub_type",
  );
  final attachments = await _queryMaps(
    db,
    "SELECT a.id, a.variant_id, a.set_id, a.mode "
    "FROM variant_set_attachments a "
    "INNER JOIN build_variants v ON v.id = a.variant_id "
    "WHERE v.build_id != '$buildId' ORDER BY a.id",
  );
  return (
    tags: tags,
    variants: variants,
    synergies: synergies,
    attachments: attachments,
  );
}

Future<
    ({
      List<Map<String, Object?>> tags,
      List<Map<String, Object?>> variants,
      List<Map<String, Object?>> synergies,
      List<Map<String, Object?>> attachments,
    })> _childRowsForBuild(AppDatabase db, String buildId) async {
  final tags = await _queryMaps(
    db,
    "SELECT build_id, tag_id FROM build_tags "
    "WHERE build_id = '$buildId' ORDER BY tag_id",
  );
  final variants = await _queryMaps(
    db,
    "SELECT id, build_id, name, notes FROM build_variants "
    "WHERE build_id = '$buildId' ORDER BY id",
  );
  final synergies = await _queryMaps(
    db,
    "SELECT build_id, type, sub_type FROM build_synergy_types "
    "WHERE build_id = '$buildId' ORDER BY type, sub_type",
  );
  final attachments = await _queryMaps(
    db,
    "SELECT a.id, a.variant_id, a.set_id, a.mode "
    "FROM variant_set_attachments a "
    "INNER JOIN build_variants v ON v.id = a.variant_id "
    "WHERE v.build_id = '$buildId' ORDER BY a.id",
  );
  return (
    tags: tags,
    variants: variants,
    synergies: synergies,
    attachments: attachments,
  );
}

void main() {
  late Directory tmp;

  setUp(() {
    tmp = Directory.systemTemp.createTempSync('auto-backup-mig-');
  });

  tearDown(() {
    if (!tmp.existsSync()) return;
    // Close-fail fixtures close for real before simulating failure — no
    // leaked handles. Cleanup failures must fail on every OS.
    tmp.deleteSync(recursive: true);
  });

  group('(a) migration preserves rows + snapshot includes WAL', () {
    test(
      'migration keeps builds/variants/tags/synergies; snapshot has WAL rows',
      () async {
        final dbPath = p.join(tmp.path, 'app.db');
        final raw = _openV1WalWriter(dbPath);
        raw.execute(
          "INSERT INTO users (bungie_membership_id, membership_type, display_name) "
          "VALUES ('m1', 3, 'Daniel')",
        );
        raw.execute(
          "INSERT INTO builds (id, user_id, name, class_name, subclass, "
          "created_at, updated_at) VALUES "
          "('b-user', 1, 'Official', 'Warlock', '{}', 't0', 't0')",
        );
        raw.execute(
          "INSERT INTO build_tags (build_id, tag_id) VALUES ('b-user', 'raid')",
        );
        raw.execute(
          "INSERT INTO build_synergy_types "
          "(build_id, type, sub_type, attached_at) "
          "VALUES ('b-user', 'element', 'void', 't0')",
        );
        raw.execute(
          "INSERT INTO build_variants "
          "(id, build_id, name, is_default, notes, created_at, updated_at) "
          "VALUES ('v1', 'b-user', 'Default', 1, 'keep-me', 't0', 't0')",
        );
        // WAL-only row (not checkpointed; writer stays open).
        raw.execute(
          "INSERT INTO builds (id, user_id, name, class_name, subclass, "
          "created_at, updated_at) VALUES "
          "('b-wal', 1, 'WalOnly', 'Hunter', '{}', 't1', 't1')",
        );

        final walFile = File('$dbPath-wal');
        expect(
          walFile.existsSync(),
          isTrue,
          reason: 'WAL sidecar must exist before snapshot while writer is open',
        );
        expect(
          walFile.lengthSync(),
          greaterThan(0),
          reason: 'WAL must hold uncheckpointed pages before snapshot',
        );

        // Snapshot while the writer stays open (WAL-only rows must be captured
        // without closing/checkpointing via a retry). Fail the test if that
        // path cannot produce a snapshot.
        final prep = prepareAppDbFileForOpen(
          dbPath,
          stampOverride: 'TESTSTAMP',
        );
        raw.close();

        expect(prep.needsUpgrade, equals(true));
        expect(prep.snapshotPath, contains('.pre-v2-'));
        expect(File(prep.snapshotPath!).lengthSync(), greaterThan(0));
        expect(prep.fromVersion, 1);

        // Opening the snapshot (still v1) shows every pre-migration row,
        // including the WAL-only build.
        final snapRaw = sqlite3.open(prep.snapshotPath!);
        try {
          final ids = snapRaw
              .select('SELECT id FROM builds ORDER BY id')
              .map((r) => r['id'] as String)
              .toList();
          expect(
            ids,
            containsAll(['b-user', 'b-wal']),
            reason: 'pre-v2 snapshot must include WAL-only rows',
          );
          final tags = snapRaw.select(
            "SELECT tag_id FROM build_tags WHERE build_id = 'b-user'",
          );
          expect(tags.single['tag_id'], 'raid');
          final syn = snapRaw.select(
            "SELECT type, sub_type FROM build_synergy_types WHERE build_id = 'b-user'",
          );
          expect(syn.single['type'], 'element');
          expect(syn.single['sub_type'], 'void');
          final vars = snapRaw.select(
            "SELECT notes FROM build_variants WHERE id = 'v1'",
          );
          expect(vars.single['notes'], 'keep-me');
        } finally {
          snapRaw.close();
        }

        final db = AppDatabase.file(dbPath);
        await db.customSelect('SELECT 1').get();
        expect(db.schemaVersion, 2);
        final versionRow =
            await db.customSelect('PRAGMA user_version').getSingle();
        _expectDriftUserVersion(versionRow.read<int>('user_version'), 2);

        final builds = await listBuilds(db, 1);
        expect(builds.map((b) => b.id).toSet(), {'b-user', 'b-wal'});
        final official = builds.firstWhere((b) => b.id == 'b-user');
        expect(official.name, 'Official');
        expect(official.origin, kBuildOriginUser);
        expect(official.tagIds, ['raid']);
        expect(official.synergyTypes.single.type, 'element');
        expect(official.synergyTypes.single.subType, 'void');
        final variants = await listVariants(db, 'b-user');
        expect(variants.single.notes, 'keep-me');
        await db.close();
      },
    );
  });

  group('(a2) mid-migration failure leaves schema + rows intact', () {
    test(
      'failure after column add restores snapshot — schemaVersion + rows intact',
      () async {
        final dbPath = p.join(tmp.path, 'app.db');
        final raw = sqlite3.open(dbPath);
        _createV1Schema(raw);
        raw.execute(
          "INSERT INTO users (bungie_membership_id, membership_type, display_name) "
          "VALUES ('m1', 3, 'Daniel')",
        );
        raw.execute(
          "INSERT INTO builds (id, user_id, name, class_name, subclass, "
          "created_at, updated_at) VALUES "
          "('b1', 1, 'Keep', 'Warlock', '{}', 't0', 't0')",
        );
        raw.close();

        Object? openError;
        try {
          await openAppDatabaseGuarded(
            dbPath,
            stampOverride: 'FAILTEST',
            upgradeHook: ({
              required int from,
              required int to,
              required String phase,
            }) async {
              if (phase == 'after_columns') {
                throw StateError('forced failure after column add');
              }
            },
          );
        } catch (e) {
          openError = e;
        }
        expect(
          openError.toString(),
          contains('forced failure after column add'),
        );

        final check = sqlite3.open(dbPath);
        try {
          _expectPragmaUserVersion(check, 1);
          final cols = check
              .select('PRAGMA table_info(builds)')
              .map((r) => r['name'] as String)
              .toSet();
          expect(
            cols.contains('origin'),
            isFalse,
            reason: 'restore from pre-v2 snapshot must drop partial ALTER',
          );
          expect(
            check.select('SELECT name FROM builds').single['name'],
            'Keep',
          );
          final tables = check
              .select(
                "SELECT name FROM sqlite_master WHERE type='table' AND name='app_meta'",
              )
              .toList();
          expect(tables, isEmpty);
        } finally {
          check.close();
        }
      },
    );
  });

  group('(B1) restore closes DB; restore-copy failure preserves files', () {
    test(
      'openAppDatabaseGuarded closes DB before restore (after_columns throw)',
      () async {
        final dbPath = p.join(tmp.path, 'app.db');
        final raw = sqlite3.open(dbPath);
        _createV1Schema(raw);
        raw.execute(
          "INSERT INTO users (bungie_membership_id, membership_type, display_name) "
          "VALUES ('m-close', 3, 'Close')",
        );
        raw.execute(
          "INSERT INTO builds (id, user_id, name, class_name, subclass, "
          "created_at, updated_at) VALUES "
          "('b-close', 1, 'PreRestore', 'Titan', '{}', 't0', 't0')",
        );
        raw.close();

        var beforeRestoreSawClosed = false;
        await expectLater(
          openAppDatabaseGuarded(
            dbPath,
            stampOverride: 'CLOSETEST',
            upgradeHook: ({
              required int from,
              required int to,
              required String phase,
            }) async {
              if (phase == 'after_columns') {
                throw StateError('abort for close-before-restore');
              }
            },
            beforeRestoreForTest: (closedDb) async {
              // Drift rejects queries on a closed database — proves close()
              // ran before restore file work (Linux rename does not).
              await expectLater(
                closedDb.customSelect('SELECT 1').get(),
                throwsA(
                  isA<StateError>().having(
                    (e) => e.message,
                    'message',
                    anyOf(
                      contains('already been closed'),
                      contains("Can't re-open a database after closing it"),
                    ),
                  ),
                ),
              );
              beforeRestoreSawClosed = true;
            },
          ),
          throwsA(
            isA<StateError>().having(
              (e) => e.message,
              'message',
              contains('abort for close-before-restore'),
            ),
          ),
        );
        expect(beforeRestoreSawClosed, isTrue);

        final check = sqlite3.open(dbPath);
        try {
          _expectPragmaUserVersion(check, 1);
          expect(
            check.select('SELECT name FROM builds').single['name'],
            'PreRestore',
          );
        } finally {
          check.close();
        }

        // Re-open without a hook must succeed after restore left a clean v1.
        final reopened = await openAppDatabaseGuarded(
          dbPath,
          stampOverride: 'CLOSETEST2',
        );
        addTearDown(reopened.close);
        expect(
          (await reopened.customSelect('PRAGMA user_version').getSingle())
              .read<int>('user_version'),
          2,
        );
        final builds = await listBuilds(reopened, 1);
        expect(builds.single.name, 'PreRestore');
      },
    );

    test(
      'when restore copy fails, app.db and snapshot stay intact; error has path',
      () async {
        final dbPath = p.join(tmp.path, 'app.db');
        final raw = sqlite3.open(dbPath);
        _createV1Schema(raw);
        raw.execute(
          "INSERT INTO users (bungie_membership_id, membership_type, display_name) "
          "VALUES ('m-rfail', 3, 'RFail')",
        );
        raw.execute(
          "INSERT INTO builds (id, user_id, name, class_name, subclass, "
          "created_at, updated_at) VALUES "
          "('b-rfail', 1, 'StillHere', 'Hunter', '{}', 't0', 't0')",
        );
        raw.close();

        await expectLater(
          openAppDatabaseGuarded(
            dbPath,
            stampOverride: 'RESTOREFAIL',
            forceRestoreFailForTest: () => true,
            upgradeHook: ({
              required int from,
              required int to,
              required String phase,
            }) async {
              if (phase == 'after_columns') {
                throw StateError('forced failure to enter restore');
              }
            },
          ),
          throwsA(
            predicate(
              (Object? e) =>
                  e.toString().contains('Snapshot path:') &&
                  e.toString().contains('.pre-v2-RESTOREFAIL'),
            ),
          ),
        );

        final snapPath = p.join(tmp.path, 'app.db.pre-v2-RESTOREFAIL');
        expect(File(dbPath).existsSync(), isTrue);
        expect(File(snapPath).existsSync(), isTrue);
        expect(File(snapPath).lengthSync(), greaterThan(0));
        expect(File('$dbPath.restore-tmp').existsSync(), isFalse);

        final check = sqlite3.open(dbPath);
        try {
          _expectPragmaUserVersion(check, 1);
          expect(
            check.select('SELECT name FROM builds').single['name'],
            'StillHere',
          );
        } finally {
          check.close();
        }

        final snap = sqlite3.open(snapPath);
        try {
          expect(
            snap.select('SELECT name FROM builds').single['name'],
            'StillHere',
          );
        } finally {
          snap.close();
        }
      },
    );

    test(
      'rename fail leaves WAL-only row intact on live app.db',
      () async {
        final dbPath = p.join(tmp.path, 'app.db');
        final seed = _openV1WalWriter(dbPath);
        seed.execute(
          "INSERT INTO users (bungie_membership_id, membership_type, display_name) "
          "VALUES ('m-wal-rename', 3, 'WalRename')",
        );
        seed.execute(
          "INSERT INTO builds (id, user_id, name, class_name, subclass, "
          "created_at, updated_at) VALUES "
          "('b-committed', 1, 'Committed', 'Warlock', '{}', 't0', 't0')",
        );
        seed.execute('PRAGMA wal_checkpoint(TRUNCATE)');
        seed.close();

        // Snapshot of committed state only (no WAL-only row yet).
        final snapPath = createPreMigrationSnapshot(
          dbPath: dbPath,
          targetVersion: driftSchemaVersionCurrent,
          stampOverride: 'WALRENAME',
        );

        final writer = sqlite3.open(dbPath);
        writer.execute('PRAGMA journal_mode = WAL');
        writer.execute('PRAGMA wal_autocheckpoint = 0');
        writer.execute(
          "INSERT INTO builds (id, user_id, name, class_name, subclass, "
          "created_at, updated_at) VALUES "
          "('b-wal-only', 1, 'WalOnly', 'Hunter', '{}', 't1', 't1')",
        );
        expect(
          File('$dbPath-wal').existsSync() &&
              File('$dbPath-wal').lengthSync() > 0,
          isTrue,
          reason: 'WAL must hold the uncheckpointed row',
        );
        expect(
          writer
              .select("SELECT id FROM builds WHERE id = 'b-wal-only'")
              .single['id'],
          'b-wal-only',
        );

        // Main file alone (no -wal sidecar) must not see the WAL-only row.
        final mainOnlyPath = p.join(tmp.path, 'app-main-only.db');
        File(dbPath).copySync(mainOnlyPath);
        final mainOnly = sqlite3.open(mainOnlyPath);
        try {
          final ids = mainOnly
              .select('SELECT id FROM builds ORDER BY id')
              .map((r) => r['id'] as String)
              .toList();
          expect(
            ids,
            equals(['b-committed']),
            reason: 'app.db without -wal must omit the WAL-only insert',
          );
        } finally {
          mainOnly.close();
        }

        expect(
          () => restoreAppDbFromPreMigrationSnapshot(
            dbPath: dbPath,
            snapshotPath: snapPath,
            forceRenameFailForTest: () => true,
          ),
          throwsA(
            isA<PreMigrationSnapshotException>().having(
              (e) => e.message,
              'message',
              contains('forced restore rename failure'),
            ),
          ),
        );

        // Live DB + WAL still have the WAL-only row (sidecars not deleted).
        expect(File('$dbPath-wal').existsSync(), isTrue);
        expect(
          writer
              .select("SELECT id FROM builds WHERE id = 'b-wal-only'")
              .single['id'],
          'b-wal-only',
        );
        expect(
          writer
              .select('SELECT id FROM builds ORDER BY id')
              .map((r) => r['id'] as String)
              .toList(),
          containsAll(['b-committed', 'b-wal-only']),
        );
        expect(
          File(p.join(tmp.path, 'app.db.restore-tmp')).existsSync(),
          equals(false),
          reason: 'failed rename must clean restore-tmp',
        );
        writer.close();
      },
    );

    test(
      'failed close refuses restore and names snapshot path',
      () async {
        final dbPath = p.join(tmp.path, 'app.db');
        final raw = sqlite3.open(dbPath);
        _createV1Schema(raw);
        raw.execute(
          "INSERT INTO users (bungie_membership_id, membership_type, display_name) "
          "VALUES ('m-closefail', 3, 'CloseFail')",
        );
        raw.execute(
          "INSERT INTO builds (id, user_id, name, class_name, subclass, "
          "created_at, updated_at) VALUES "
          "('b-closefail', 1, 'KeepClose', 'Titan', '{}', 't0', 't0')",
        );
        raw.close();

        var restoreAttempted = false;
        await expectLater(
          openAppDatabaseGuarded(
            dbPath,
            stampOverride: 'CLOSEFAIL',
            upgradeHook: ({
              required int from,
              required int to,
              required String phase,
            }) async {
              if (phase == 'after_columns') {
                throw StateError('abort after columns for close-fail');
              }
            },
            forceCloseFailForTest: () async {
              throw StateError('simulated close failure');
            },
            forceRestoreFailForTest: () {
              restoreAttempted = true;
              return true;
            },
          ),
          throwsA(
            isA<StateError>().having(
              (e) => e.message,
              'message',
              allOf(
                contains('Refusing restore'),
                contains('Snapshot path:'),
                contains('.pre-v2-CLOSEFAIL'),
                contains('simulated close failure'),
              ),
            ),
          ),
        );
        expect(restoreAttempted, isFalse);

        final check = sqlite3.open(dbPath);
        try {
          _expectPragmaUserVersion(check, 1);
          expect(
            check.select('SELECT name FROM builds').single['name'],
            'KeepClose',
          );
        } finally {
          check.close();
        }
      },
    );
  });

  group('(B2) idempotent upgrade when columns already present', () {
    test(
      'v2 DB with user_version forced to 1 opens intact at user_version 2',
      () async {
        final dbPath = p.join(tmp.path, 'app.db');
        prepareAppDbFileForOpen(dbPath, stampOverride: 'idem');
        final created = AppDatabase.file(dbPath);
        await created.customSelect('SELECT 1').get();
        final userId = await insertUser(
          created,
          bungieMembershipId: 'm-idem',
          membershipType: 3,
          displayName: 'Idem',
        );
        await createBuildRecord(
          created,
          userId,
          id: 'b-idem',
          name: 'AlreadyV2',
          className: 'Warlock',
          now: '2026-03-09T12:00:00.000Z',
        );
        await created.close();
        _expectFileUserVersion(dbPath, 2);

        final raw = sqlite3.open(dbPath);
        raw.execute('PRAGMA user_version = 1');
        raw.close();
        _expectFileUserVersion(dbPath, 1);

        final db = await openAppDatabaseGuarded(
          dbPath,
          stampOverride: 'idem-reopen',
        );
        addTearDown(db.close);
        final versionRow =
            await db.customSelect('PRAGMA user_version').getSingle();
        _expectDriftUserVersion(versionRow.read<int>('user_version'), 2);
        final builds = await listBuilds(db, userId);
        expect(builds.single.id, 'b-idem');
        expect(builds.single.name, 'AlreadyV2');
        expect(builds.single.origin, kBuildOriginUser);
      },
    );
  });

  group('(b)(b2) import transaction + attention', () {
    test(
      'N backups → N rows; second run 0; crash before commit → 0 + no marker',
      () async {
        final db = AppDatabase.memory();
        addTearDown(db.close);
        final userId = await insertUser(
          db,
          bungieMembershipId: 'm-imp',
          membershipType: 3,
        );
        const now = '2026-03-09T12:00:00.000Z';
        final backups = [
          for (var i = 0; i < 3; i++)
            AutoBackupInsert(
              backupId: 'bk-$i',
              name: '2026-03-09 12:0$i PM Warlock Equipped',
              createdAt: now,
              wornLoadoutJson: '{"armor":{},"weapons":{}}',
            ),
        ];

        final first = await importCharacterBackupsInTransaction(
          db,
          userId: userId,
          backups: backups,
          now: now,
        );
        expect(first.insertedCount, 3);
        expect(await getAppMeta(db, kMetaCharacterBackupsImportDone), '1');
        expect(await isCharacterBackupsImportDone(db), equals(true));

        final second = await importCharacterBackupsInTransaction(
          db,
          userId: userId,
          backups: backups,
          now: now,
        );
        expect(second.insertedCount, 0);
        expect(second.alreadyDone, equals(true));

        final listed = await listAutoBackupBuilds(db, userId);
        expect(listed.length, 3);

        // Crash-before-commit path on a fresh DB.
        final db2 = AppDatabase.memory();
        addTearDown(db2.close);
        final user2 = await insertUser(
          db2,
          bungieMembershipId: 'm-crash',
          membershipType: 3,
        );
        final crashed = await importCharacterBackupsInTransaction(
          db2,
          userId: user2,
          backups: backups,
          now: now,
          crashBeforeCommitForTest: () => true,
        );
        expect(crashed.insertedCount, 0);
        expect(crashed.markerSet, isFalse);
        expect(
          crashed.attentionMessage,
          contains('character_backups import failed'),
        );
        expect(
          await getCharacterBackupsImportAttention(db2),
          contains('character_backups import failed'),
        );
        expect(await isCharacterBackupsImportDone(db2), isFalse);
        expect(await listAutoBackupBuilds(db2, user2), isEmpty);
      },
    );

    test('attention path inserts 0 and leaves marker unset', () async {
      final db = AppDatabase.memory();
      addTearDown(db.close);
      final userId = await insertUser(
        db,
        bungieMembershipId: 'm-att',
        membershipType: 3,
      );
      final result = await importCharacterBackupsInTransaction(
        db,
        userId: userId,
        backups: const [],
        attentionMessage: 'character_backups corrupt JSON',
        now: '2026-03-09T12:00:00.000Z',
      );
      expect(result.insertedCount, 0);
      expect(result.markerSet, isFalse);
      expect(result.attentionMessage, 'character_backups corrupt JSON');
      expect(await isCharacterBackupsImportDone(db), isFalse);
      expect(
        await getCharacterBackupsImportAttention(db),
        'character_backups corrupt JSON',
      );
    });
  });

  group('(d)(e) promote + cleanup', () {
    test('promote flips origin and excludes from cleanup', () async {
      final db = AppDatabase.memory();
      addTearDown(db.close);
      final userId = await insertUser(
        db,
        bungieMembershipId: 'm-prom',
        membershipType: 3,
      );
      const now = '2026-03-09T12:00:00.000Z';
      await insertAutoBackupBuild(
        db,
        userId,
        const AutoBackupInsert(
          backupId: 'p1',
          name: '2026-03-09 12:00 PM Warlock Equipped',
          createdAt: now,
          wornLoadoutJson: '{}',
        ),
        now: now,
      );
      final id = autoBackupBuildId('p1');
      await updateBuildRecord(
        db,
        userId,
        id,
        notes: const Value('kept notes'),
        now: now,
      );
      final promoted = await promoteAutoBackupToUserBuild(
        db,
        userId,
        id,
        newName: 'My Official',
        now: '2026-03-09T13:00:00.000Z',
      );
      expect(promoted!.origin, kBuildOriginUser);
      expect(promoted.name, 'My Official');
      expect(promoted.notes, 'kept notes');
      final variants = await listVariants(db, id);
      expect(variants, isNotEmpty);

      final auto = await listAutoBackupBuilds(db, userId);
      expect(auto.where((e) => e.build.id == id), isEmpty);

      final deleted = await deleteUntouchedAutoBackups(db, userId, [id]);
      expect(deleted, isEmpty);
      expect((await getBuild(db, userId, id))!.origin, kBuildOriginUser);
    });

    test(
      'cleanup deletes only ticked untouched; preserves other children; '
      'edit-after-list deletes 0',
      () async {
        final db = AppDatabase.memory();
        addTearDown(db.close);
        final userId = await insertUser(
          db,
          bungieMembershipId: 'm-clean',
          membershipType: 3,
        );
        const now = '2026-03-09T12:00:00.000Z';
        await insertAutoBackupBuild(
          db,
          userId,
          const AutoBackupInsert(
            backupId: 'u1',
            name: '2026-03-09 12:00 PM Warlock Equipped',
            createdAt: now,
            wornLoadoutJson: '{}',
          ),
          now: now,
        );
        await insertAutoBackupBuild(
          db,
          userId,
          const AutoBackupInsert(
            backupId: 'u2',
            name: '2026-03-09 12:01 PM Warlock Equipped',
            createdAt: now,
            wornLoadoutJson: '{}',
          ),
          now: now,
        );
        await insertAutoBackupBuild(
          db,
          userId,
          const AutoBackupInsert(
            backupId: 'ed',
            name: '2026-03-09 12:02 PM Warlock Equipped',
            createdAt: now,
            wornLoadoutJson: '{}',
          ),
          now: now,
        );
        // Edit one so it cannot be selected / deleted.
        await updateBuildRecord(
          db,
          userId,
          autoBackupBuildId('ed'),
          name: 'Renamed',
          now: '2026-03-09T13:00:00.000Z',
        );

        final listed = await listAutoBackupBuilds(db, userId);
        final untouchedIds = [
          for (final e in listed)
            if (e.untouched) e.build.id,
        ];
        expect(untouchedIds, containsAll([
          autoBackupBuildId('u1'),
          autoBackupBuildId('u2'),
        ]));
        expect(untouchedIds, isNot(contains(autoBackupBuildId('ed'))));

        // Sibling user build with tag + synergy + set attachment (FK: sets).
        await createBuildRecord(
          db,
          userId,
          id: 'other',
          name: 'Other',
          className: 'Warlock',
          tagIds: const ['keep-tag'],
          synergyTypes: const [
            SynergyTypeDesignationRecord(type: 'activity', subType: 'raid'),
          ],
          now: now,
        );
        await createVariantRecord(
          db,
          id: 'other-v',
          buildId: 'other',
          name: 'Default',
          isDefault: true,
          now: now,
        );
        await createSetRecord(
          db,
          userId,
          id: 'other-set',
          name: 'Other Set',
          type: 'armor',
          now: now,
        );
        await replaceAttachments(
          db,
          'other-v',
          const [
            AttachmentWrite(setId: 'other-set', mode: 'live'),
          ],
          now,
        );

        // Give u1 a tag so we can prove its children cascade away.
        await updateBuildRecord(
          db,
          userId,
          autoBackupBuildId('u1'),
          tagIds: const ['u1-only-tag'],
          // Keep createdAt==updatedAt semantics? Tag-only with same now still
          // makes it touched (tagIds non-empty). Use a separate disposable
          // build for cascade proof instead — re-seed untouched u1 children
          // via default variant only (insertAutoBackupBuild already added it).
          now: now,
        );
        // Tag makes u1 touched — restore untouched u1 for the delete path by
        // using a fresh untouched backup id for the cascade target.
        await insertAutoBackupBuild(
          db,
          userId,
          const AutoBackupInsert(
            backupId: 'u1b',
            name: '2026-03-09 12:03 PM Warlock Equipped',
            createdAt: now,
            wornLoadoutJson: '{}',
          ),
          now: now,
        );
        final u1 = autoBackupBuildId('u1b');
        // Attach a synergy to the already-touched u1 (old) so it still has
        // children that must not affect the other snapshot — optional.
        final u1ChildrenBefore = await _childRowsForBuild(db, u1);
        expect(u1ChildrenBefore.variants, isNotEmpty);

        final otherSnapshot = await _childRowsExcludingBuild(db, u1);
        expect(otherSnapshot.tags.any((r) => r['build_id'] == 'other'), isTrue);
        expect(
          otherSnapshot.synergies.any((r) => r['build_id'] == 'other'),
          isTrue,
        );
        expect(otherSnapshot.attachments, isNotEmpty);

        final deleted = await deleteUntouchedAutoBackups(db, userId, [u1]);
        expect(deleted, [u1]);
        expect(await getBuild(db, userId, u1), isNull);

        final u1ChildrenAfter = await _childRowsForBuild(db, u1);
        expect(u1ChildrenAfter.tags, isEmpty);
        expect(u1ChildrenAfter.variants, isEmpty);
        expect(u1ChildrenAfter.synergies, isEmpty);
        expect(u1ChildrenAfter.attachments, isEmpty);

        final otherAfter = await _childRowsExcludingBuild(db, u1);
        expect(otherAfter.tags, equals(otherSnapshot.tags));
        expect(otherAfter.variants, equals(otherSnapshot.variants));
        expect(otherAfter.synergies, equals(otherSnapshot.synergies));
        expect(otherAfter.attachments, equals(otherSnapshot.attachments));

        expect(
          (await getBuild(db, userId, autoBackupBuildId('u2')))!.origin,
          kBuildOriginAutoBackup,
        );
        expect(
          (await getBuild(db, userId, 'other'))!.origin,
          kBuildOriginUser,
        );
        expect((await getBuild(db, userId, 'other'))!.tagIds, ['keep-tag']);

        // --- edit-after-list cases: each makes cleanup delete 0 ---
        Future<void> expectEditBlocksCleanup(
          String backupId,
          Future<void> Function(String id) edit,
        ) async {
          await insertAutoBackupBuild(
            db,
            userId,
            AutoBackupInsert(
              backupId: backupId,
              name: '2026-03-09 12:10 PM Warlock Equipped',
              createdAt: now,
              wornLoadoutJson: '{}',
            ),
            now: now,
          );
          final id = autoBackupBuildId(backupId);
          final beforeList = await listAutoBackupBuilds(db, userId);
          expect(
            beforeList.any((e) => e.build.id == id && e.untouched),
            isTrue,
          );
          await edit(id);
          final deletedEdit =
              await deleteUntouchedAutoBackups(db, userId, [id]);
          expect(
            deletedEdit,
            isEmpty,
            reason: 'edit-after-list ($backupId) must delete 0',
          );
          expect(await getBuild(db, userId, id), isNotNull);
        }

        await expectEditBlocksCleanup('edit-tag', (id) async {
          await updateBuildRecord(
            db,
            userId,
            id,
            tagIds: const ['after-list-tag'],
            now: '2026-03-09T14:00:00.000Z',
          );
        });

        await expectEditBlocksCleanup('edit-syn', (id) async {
          await updateBuildRecord(
            db,
            userId,
            id,
            synergyTypes: const [
              SynergyTypeDesignationRecord(type: 'element', subType: 'solar'),
            ],
            now: '2026-03-09T14:01:00.000Z',
          );
        });

        await expectEditBlocksCleanup('edit-vnotes', (id) async {
          final variants = await listVariants(db, id);
          await updateVariantRecord(
            db,
            id,
            variants.single.id,
            notes: const Value('touched variant'),
            now: '2026-03-09T14:02:00.000Z',
          );
        });

        await expectEditBlocksCleanup('edit-field', (id) async {
          await updateBuildRecord(
            db,
            userId,
            id,
            pinnedSuper: const Value('Golden Gun'),
            exoticArmorName: const Value('Orpheus Rig'),
            now: '2026-03-09T14:03:00.000Z',
          );
        });
      },
    );
  });

  group('(f) weekly banner', () {
    test('at most once / 7 days; off when toggle off or 0 untouched', () async {
      final db = AppDatabase.memory();
      addTearDown(db.close);
      final t0 = DateTime.utc(2026, 3, 1, 12);
      expect(
        await shouldShowAutoBackupCleanupBanner(
          db,
          untouchedCount: 0,
          nowUtc: t0,
        ),
        equals(false),
      );
      expect(
        await shouldShowAutoBackupCleanupBanner(
          db,
          untouchedCount: 2,
          nowUtc: t0,
        ),
        equals(true),
      );
      await setAutoBackupBannerLastShown(db, t0);
      expect(
        await shouldShowAutoBackupCleanupBanner(
          db,
          untouchedCount: 2,
          nowUtc: t0.add(const Duration(days: 3)),
        ),
        equals(false),
      );
      expect(
        await shouldShowAutoBackupCleanupBanner(
          db,
          untouchedCount: 2,
          nowUtc: t0.add(const Duration(days: 7)),
        ),
        equals(true),
      );
      await setAutoBackupCleanupBannerEnabled(db, false);
      expect(
        await shouldShowAutoBackupCleanupBanner(
          db,
          untouchedCount: 2,
          nowUtc: t0.add(const Duration(days: 14)),
        ),
        equals(false),
      );
    });
  });

  group('stable auto-backup user', () {
    test(
      'ensureAutoBackupUserId stays stable after Bungie synced user appears',
      () async {
        final db = AppDatabase.memory();
        addTearDown(db.close);
        const now = '2026-03-09T12:00:00.000Z';

        final autoUserId = await ensureAutoBackupUserId(db);
        expect(autoUserId, greaterThan(0));
        final autoUser = await getUser(db, autoUserId);
        expect(
          autoUser!.bungieMembershipId,
          kAutoBackupLibraryMembershipId,
        );

        await insertAutoBackupBuild(
          db,
          autoUserId,
          const AutoBackupInsert(
            backupId: 'stable-1',
            name: '2026-03-09 12:00 PM Warlock Equipped',
            createdAt: now,
            wornLoadoutJson: '{}',
          ),
          now: now,
        );
        expect(
          (await listAutoBackupBuilds(db, autoUserId)).length,
          1,
        );

        // A real Bungie-synced user appears (inventory sync meta).
        final bungieUser = await ensureUser(
          db,
          bungieMembershipId: '4611686018461234567',
          membershipType: 3,
          displayName: 'Guardian',
        );
        await db.into(db.inventorySyncMeta).insert(
              InventorySyncMetaCompanion.insert(
                userId: Value(bungieUser.id),
                lastFullSyncAt: const Value('2026-03-09T12:30:00.000Z'),
                syncVersion: const Value(1),
                itemCount: const Value(10),
              ),
            );
        final lastSynced = await findLastSyncedBungieUser(db);
        expect(lastSynced!.id, bungieUser.id);
        expect(lastSynced.id, isNot(autoUserId));

        final again = await ensureAutoBackupUserId(db);
        expect(again, autoUserId);
        final listed = await listAutoBackupBuilds(db, again);
        expect(listed.length, 1);
        expect(listed.single.build.backupId, 'stable-1');
      },
    );
  });

  group('snapshot failure aborts', () {
    test('prepareAppDbFileForOpen throws and leaves DB at v1', () {
      final dbPath = p.join(tmp.path, 'app.db');
      final raw = sqlite3.open(dbPath);
      _createV1Schema(raw);
      raw.close();

      expect(
        () => prepareAppDbFileForOpen(
          dbPath,
          forceFailForTest: () => true,
        ),
        throwsA(isA<PreMigrationSnapshotException>()),
      );
      _expectFileUserVersion(dbPath, 1);
    });
  });

  group('older app vs newer schema', () {
    test('schemaVersion 1 binary refuses v2 DB; user_version stays 2', () async {
      final dbPath = p.join(tmp.path, 'app-newer.db');
      prepareAppDbFileForOpen(dbPath, stampOverride: 'refuse');
      final current = AppDatabase.file(dbPath);
      await current.customSelect('SELECT 1').get();
      await current.close();
      _expectFileUserVersion(dbPath, 2);

      final legacy = _SchemaV1AppDatabase(NativeDatabase(File(dbPath)));
      await expectLater(
        () => legacy.customSelect('SELECT 1').get(),
        throwsA(
          isA<StateError>().having(
            (e) => e.message,
            'message',
            contains('Refuse opening app.db schemaVersion 2'),
          ),
        ),
      );
      await legacy.close();
      // Downgrade must not rewrite PRAGMA user_version.
      _expectFileUserVersion(dbPath, 2);
    });
  });
}

/// Simulates an older app binary still on schemaVersion 1.
class _SchemaV1AppDatabase extends AppDatabase {
  _SchemaV1AppDatabase(super.e);

  @override
  int get schemaVersion => 1;
}
