import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:destiny2_db/destiny2_db.dart';
import 'package:destiny2_storage/destiny2_storage.dart';
import 'package:destiny2_windows_host/new_ui/apply/character_backup_build_store.dart';
import 'package:destiny2_windows_host/new_ui/apply/character_backups_db_import.dart';
import 'package:destiny2_windows_host/new_ui/apply/db_character_backup_store.dart';
import 'package:destiny2_windows_host/new_ui/apply/worn_item_identity.dart';
import 'package:destiny2_windows_host/new_ui/apply/worn_loadout.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  late Directory tempDir;
  late StorageRoot root;
  late AppDatabase db;

  setUp(() async {
    resetCharacterBackupsImportFutureForTest();
    tempDir = await Directory.systemTemp.createTemp('char_backup_import_');
    root = StorageRoot(basePath: tempDir.path);
    await Directory(root.buildsDir).create(recursive: true);
    db = AppDatabase.memory();
  });

  tearDown(() async {
    await db.close();
    if (await tempDir.exists()) {
      await tempDir.delete(recursive: true);
    }
  });

  WornLoadout sampleWorn() => const WornLoadout(
        armor: {
          'helmet': WornItemIdentity(name: 'Dawn Chorus'),
        },
        weapons: {
          'kinetic': WornItemIdentity(name: 'Ergo Sum'),
        },
        subclass: WornItemIdentity(name: 'Prismatic'),
      );

  Future<void> seedJson({
    required List<Map<String, dynamic>> backups,
    String? bakStamp,
  }) async {
    final payload = <String, dynamic>{
      'schemaVersion': kCharacterBackupSchemaVersion,
      'backups': backups,
    };
    final text =
        '${const JsonEncoder.withIndent('  ').convert(payload)}\n';
    await File(root.characterBackupsPath).writeAsString(text);
    if (bakStamp != null) {
      await File('${root.characterBackupsPath}.bak-$bakStamp')
          .writeAsString(text);
    }
  }

  test('(c) character_backups.json and .bak files stay byte-identical after import',
      () async {
    await seedJson(
      backups: [
        {
          'id': 'bk-1',
          'name': '2026-03-09 12:00 PM Warlock Equipped',
          'createdAt': '2026-03-09T12:00:00.000Z',
          'worn': sampleWorn().toJson(),
        },
        {
          'id': 'bk-2',
          'name': '2026-03-09 12:01 PM Warlock Equipped',
          'createdAt': '2026-03-09T12:01:00.000Z',
          'worn': sampleWorn().toJson(),
        },
      ],
      bakStamp: 'stamp1',
    );
    final primaryBefore =
        await File(root.characterBackupsPath).readAsBytes();
    final bakBefore =
        await File('${root.characterBackupsPath}.bak-stamp1').readAsBytes();

    final result = await maybeImportCharacterBackups(db: db, root: root);
    expect(result.insertedCount, 2);
    expect(await getAppMeta(db, kMetaCharacterBackupsImportDone), '1');

    final primaryAfter =
        await File(root.characterBackupsPath).readAsBytes();
    final bakAfter =
        await File('${root.characterBackupsPath}.bak-stamp1').readAsBytes();
    expect(
      primaryAfter,
      orderedEquals(primaryBefore),
      reason: 'import must not rewrite character_backups.json',
    );
    expect(
      bakAfter,
      orderedEquals(bakBefore),
      reason: 'import must not rewrite .bak-* siblings',
    );
  });

  test('(b2) corrupt JSON and oversize each give 0 rows, no marker, unchanged file, attention',
      () async {
    await File(root.characterBackupsPath).writeAsString('{not-json');
    final before = await File(root.characterBackupsPath).readAsBytes();

    final corrupt = await maybeImportCharacterBackups(db: db, root: root);
    expect(corrupt.insertedCount, 0);
    expect(corrupt.markerSet, isFalse);
    expect(corrupt.attentionMessage, contains('corrupt JSON'));
    expect(
      await File(root.characterBackupsPath).readAsBytes(),
      orderedEquals(before),
    );
    expect(
      await getCharacterBackupsImportAttention(db),
      contains('corrupt JSON'),
    );

    // Fresh DB for oversize path.
    await db.close();
    db = AppDatabase.memory();
    final big = Uint8List(100);
    await File(root.characterBackupsPath).writeAsBytes(big);
    final beforeOversize = await File(root.characterBackupsPath).readAsBytes();
    final oversize = await maybeImportCharacterBackups(
      db: db,
      root: root,
      maxBytes: 16,
    );
    expect(oversize.insertedCount, 0);
    expect(oversize.markerSet, isFalse);
    expect(oversize.attentionMessage, contains('size limit'));
    expect(
      await File(root.characterBackupsPath).readAsBytes(),
      orderedEquals(beforeOversize),
    );
    expect(
      await getCharacterBackupsImportAttention(db),
      contains('size limit'),
    );
    expect(await isCharacterBackupsImportDone(db), equals(false));
  });

  test('(b2) wrong-schema JSON: 0 rows, no marker, file unchanged, attention',
      () async {
    resetCharacterBackupsImportFutureForTest();
    const wrong =
        '{"schemaVersion":99,"backups":[{"id":"x","name":"n","createdAt":"t","worn":{}}]}';
    await File(root.characterBackupsPath).writeAsString(wrong);
    final before = await File(root.characterBackupsPath).readAsBytes();
    final result = await maybeImportCharacterBackups(db: db, root: root);
    expect(result.insertedCount, 0);
    expect(result.markerSet, isFalse);
    expect(result.attentionMessage, contains('unsupported schemaVersion'));
    expect(
      await File(root.characterBackupsPath).readAsBytes(),
      orderedEquals(before),
    );
    expect(await isCharacterBackupsImportDone(db), isFalse);
    expect(
      await getCharacterBackupsImportAttention(db),
      contains('unsupported schemaVersion'),
    );
  });

  test('(c2) backup before import then import appears exactly once', () async {
    final fileStore = CharacterBackupBuildStore(
      root: root,
      idFactory: () => 'pre-import',
      backupStampForTest: 'pre',
    );
    await fileStore.saveBackup(
      name: '2026-03-09 11:00 AM Warlock Equipped',
      worn: sampleWorn(),
    );

    final result = await maybeImportCharacterBackups(db: db, root: root);
    expect(result.insertedCount, 1);
    expect(await isCharacterBackupsImportDone(db), equals(true));

    final listed = await listAutoBackupBuilds(db, await resolveAutoBackupUserId(db));
    expect(listed.length, 1);
    expect(listed.single.build.backupId, 'pre-import');

    // Second import adds 0.
    final again = await maybeImportCharacterBackups(db: db, root: root);
    expect(again.insertedCount, 0);
    expect(again.alreadyDone, equals(true));
    expect(
      (await listAutoBackupBuilds(db, await resolveAutoBackupUserId(db))).length,
      1,
    );
  });

  test('(g) after marker, saveBackup never writes character_backups.json or .bak',
      () async {
    final userId = await resolveAutoBackupUserId(db);
    await markCharacterBackupsImportDone(db);

    // Seed a JSON file that must stay untouched.
    await Directory(root.buildsDir).create(recursive: true);
    const seed = '{"schemaVersion":1,"backups":[]}\n';
    await File(root.characterBackupsPath).writeAsString(seed);
    final before = await File(root.characterBackupsPath).readAsBytes();

    final store = RoutingCharacterBackupStore(
      db: db,
      userId: userId,
      fileStore: CharacterBackupBuildStore(root: root),
      dbStore: DbCharacterBackupStore(
        db: db,
        userId: userId,
        idFactory: () => 'db-only-1',
      ),
    );
    await store.saveBackup(
      name: '2026-03-09 3:00 PM Warlock Equipped',
      worn: sampleWorn(),
    );

    expect(
      await File(root.characterBackupsPath).readAsBytes(),
      orderedEquals(before),
    );
    final bakFiles = Directory(root.buildsDir)
        .listSync()
        .whereType<File>()
        .where((f) => f.path.contains('.bak-'))
        .toList();
    expect(bakFiles, isEmpty);

    final rows = await listAutoBackupBuilds(db, userId);
    expect(rows.length, 1);
    expect(rows.single.build.backupId, 'db-only-1');
  });

  test('(h) DB write that throws cancels via CharacterBackupBuildStoreException',
      () async {
    final userId = await resolveAutoBackupUserId(db);
    await markCharacterBackupsImportDone(db);

    final throwing = _ThrowingDbStore();
    final store = RoutingCharacterBackupStore(
      db: db,
      userId: userId,
      fileStore: CharacterBackupBuildStore(root: root),
      dbStore: throwing,
    );

    expect(
      () => store.saveBackup(name: 'x', worn: sampleWorn()),
      throwsA(isA<CharacterBackupBuildStoreException>()),
    );
    // No DB row and no JSON write.
    expect(await listAutoBackupBuilds(db, userId), isEmpty);
    expect(await File(root.characterBackupsPath).exists(), isFalse);
  });
}

class _ThrowingDbStore implements CharacterBackupStoreApi {
  @override
  Future<List<CharacterBackupBuildRecord>> loadAll() async => const [];

  @override
  Future<CharacterBackupBuildRecord> saveBackup({
    required String name,
    required WornLoadout worn,
    DateTime? createdAt,
    String? exoticArmorName,
    String? exoticWeaponName,
  }) async {
    throw CharacterBackupBuildStoreException('forced DB write failure');
  }
}
