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

void main() {
  late Directory tmp;

  setUp(() {
    tmp = Directory.systemTemp.createTempSync('auto-backup-mig-');
  });

  tearDown(() {
    if (tmp.existsSync()) {
      tmp.deleteSync(recursive: true);
    }
  });

  group('(a) migration preserves rows + snapshot includes WAL', () {
    test(
      'migration keeps builds/variants/tags/synergies; snapshot has WAL rows',
      () async {
        final dbPath = p.join(tmp.path, 'app.db');
        final raw = sqlite3.open(dbPath);
        _createV1Schema(raw);
        raw.execute("PRAGMA journal_mode = WAL");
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
        // WAL-only row (not checkpointed before snapshot).
        raw.execute(
          "INSERT INTO builds (id, user_id, name, class_name, subclass, "
          "created_at, updated_at) VALUES "
          "('b-wal', 1, 'WalOnly', 'Hunter', '{}', 't1', 't1')",
        );
        raw.close();

        final prep = prepareAppDbFileForOpen(
          dbPath,
          stampOverride: 'TESTSTAMP',
        );
        expect(prep.needsUpgrade, equals(true));
        expect(prep.snapshotPath, contains('.pre-v2-'));
        expect(File(prep.snapshotPath!).lengthSync(), greaterThan(0));
        expect(prep.fromVersion, 1);

        // Opening the snapshot (still v1) shows every pre-migration row,
        // including the WAL-only build.
        final snapRaw = sqlite3.open(prep.snapshotPath!);
        try {
          // Attach WAL sidecars if copy-fallback wrote them.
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
        expect(versionRow.read<int>('user_version'), 2);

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
        expect(openError.toString(), contains('forced failure after column add'));

        final check = sqlite3.open(dbPath);
        try {
          expect(check.select('PRAGMA user_version').first['user_version'], 1);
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
      // Restore untouched-ish notes for promote keep check — set notes then promote.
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
      'cleanup deletes only ticked untouched; edited after list deletes 0',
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

        // Seed a sibling user build with a tag to prove no cross-delete.
        await createBuildRecord(
          db,
          userId,
          id: 'other',
          name: 'Other',
          className: 'Warlock',
          tagIds: const ['keep-tag'],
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

        final deleted = await deleteUntouchedAutoBackups(
          db,
          userId,
          [autoBackupBuildId('u1')],
        );
        expect(deleted, [autoBackupBuildId('u1')]);
        expect(await getBuild(db, userId, autoBackupBuildId('u1')), isNull);
        expect(
          (await getBuild(db, userId, autoBackupBuildId('u2')))!.origin,
          kBuildOriginAutoBackup,
        );
        expect(
          (await getBuild(db, userId, 'other'))!.origin,
          kBuildOriginUser,
        );
        expect((await getBuild(db, userId, 'other'))!.tagIds, ['keep-tag']);

        // Edit after list: cleanup of that id deletes 0.
        final still = autoBackupBuildId('u2');
        await updateBuildRecord(
          db,
          userId,
          still,
          notes: const Value('touched'),
          now: '2026-03-09T14:00:00.000Z',
        );
        final deleted2 = await deleteUntouchedAutoBackups(db, userId, [still]);
        expect(deleted2, isEmpty);
        expect(
          (await getBuild(db, userId, still))!.notes,
          'touched',
        );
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
      expect(readSqliteUserVersion(dbPath), 1);
    });
  });

  group('older app vs newer schema', () {
    test('schemaVersion 1 binary refuses v2 DB; user_version stays 2', () async {
      final dbPath = p.join(tmp.path, 'app-newer.db');
      prepareAppDbFileForOpen(dbPath, stampOverride: 'refuse');
      final current = AppDatabase.file(dbPath);
      await current.customSelect('SELECT 1').get();
      await current.close();
      expect(readSqliteUserVersion(dbPath), equals(2));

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
      expect(readSqliteUserVersion(dbPath), 2);
    });
  });
}

/// Simulates an older app binary still on schemaVersion 1.
class _SchemaV1AppDatabase extends AppDatabase {
  _SchemaV1AppDatabase(super.e);

  @override
  int get schemaVersion => 1;
}
