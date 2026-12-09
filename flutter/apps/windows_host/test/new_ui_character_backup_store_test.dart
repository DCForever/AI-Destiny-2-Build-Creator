import 'dart:io';

import 'package:destiny2_storage/destiny2_storage.dart';
import 'package:destiny2_windows_host/new_ui/apply/character_backup_build_store.dart';
import 'package:destiny2_windows_host/new_ui/apply/worn_item_identity.dart';
import 'package:destiny2_windows_host/new_ui/apply/worn_loadout.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  late Directory tempDir;
  late StorageRoot root;

  setUp(() async {
    tempDir = await Directory.systemTemp.createTemp('char_backup_');
    root = StorageRoot(basePath: tempDir.path);
  });

  tearDown(() async {
    if (await tempDir.exists()) {
      await tempDir.delete(recursive: true);
    }
  });

  WornLoadout sampleWorn({String helmet = 'Dawn Chorus'}) {
    return WornLoadout(
      armor: {
        'helmet': WornItemIdentity.fromName(helmet),
      },
      weapons: {
        'kinetic': WornItemIdentity.fromName('Ergo Sum'),
      },
      subclass: WornItemIdentity.fromName('Prismatic'),
      fragments: const [WornItemIdentity(name: 'Facet of Courage')],
      mods: const [WornItemIdentity(name: 'Powerful Friends')],
    );
  }

  test('saveBackup creates exactly one build and keeps older backups', () async {
    final store = CharacterBackupBuildStore(
      root: root,
      idFactory: () => 'id-1',
      backupStampForTest: 'stamp1',
    );
    final first = await store.saveBackup(
      name: '2026-12-07 1:57 PM Warlock Equipped',
      worn: sampleWorn(),
    );
    expect(first.id, 'id-1');
    expect(first.name, '2026-12-07 1:57 PM Warlock Equipped');

    final store2 = CharacterBackupBuildStore(
      root: root,
      idFactory: () => 'id-2',
      backupStampForTest: 'stamp2',
    );
    await store2.saveBackup(
      name: '2026-12-07 2:00 PM Warlock Equipped',
      worn: sampleWorn(helmet: 'Starfire Protocol'),
    );

    final all = await CharacterBackupBuildStore(root: root).loadAll();
    expect(all.map((b) => b.id).toList(), ['id-1', 'id-2']);
    final primary = await File(root.characterBackupsPath).readAsString();
    expect(primary.contains('id-1'), isTrue);
    expect(primary.contains('id-2'), isTrue);
    final bak = await File('${root.characterBackupsPath}.bak-stamp2').readAsString();
    expect(bak.contains('id-1'), isTrue);
    expect(bak.contains('id-2'), isFalse);
  });

  test('unique ids even when names share the same minute', () async {
    final store = CharacterBackupBuildStore(
      root: root,
      idFactory: () => 'unique-a',
      backupStampForTest: 'a',
    );
    await store.saveBackup(name: 'same name', worn: sampleWorn());
    final store2 = CharacterBackupBuildStore(
      root: root,
      idFactory: () => 'unique-b',
      backupStampForTest: 'b',
    );
    await store2.saveBackup(name: 'same name', worn: sampleWorn());
    final all = await CharacterBackupBuildStore(root: root).loadAll();
    expect(all.map((b) => b.id).toSet().length, 2);
    expect(all.every((b) => b.name == 'same name'), isTrue);
  });

  test('corrupt store fails closed and is not rewritten', () async {
    await Directory(root.buildsDir).create(recursive: true);
    final file = File(root.characterBackupsPath);
    await file.writeAsString('{not-json');
    final before = await file.readAsString();
    final store = CharacterBackupBuildStore(root: root);
    expect(
      () => store.loadAll(),
      throwsA(isA<CharacterBackupBuildStoreException>()),
    );
    expect(
      () => store.saveBackup(name: 'x', worn: sampleWorn()),
      throwsA(isA<CharacterBackupBuildStoreException>()),
    );
    expect(await file.readAsString(), before);
  });

  test('store path is under StorageRoot builds/, not matrix', () {
    expect(
      root.characterBackupsPath,
      endsWith('${Platform.pathSeparator}builds'
          '${Platform.pathSeparator}character_backups.json'),
    );
    expect(root.characterBackupsPath.contains('warlock'), isFalse);
    expect(root.characterBackupsPath.contains('matrix'), isFalse);
  });
}
