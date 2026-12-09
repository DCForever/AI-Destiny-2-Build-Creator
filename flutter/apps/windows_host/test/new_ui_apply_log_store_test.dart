import 'dart:convert';
import 'dart:io';

import 'package:destiny2_app/destiny2_app.dart';
import 'package:destiny2_storage/destiny2_storage.dart';
import 'package:destiny2_windows_host/new_ui/apply/apply_log_store.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  late Directory tempDir;
  late StorageRoot root;

  setUp(() async {
    tempDir = await Directory.systemTemp.createTemp('apply_log_store_');
    root = StorageRoot(basePath: tempDir.path);
  });

  tearDown(() async {
    if (await tempDir.exists()) {
      await tempDir.delete(recursive: true);
    }
  });

  ApplyLogEntry sample({
    required String buildId,
    String buildName = 'Dawn Chorus + Ergo Sum',
    String result = kApplyLogResultSucceeded,
  }) {
    return ApplyLogEntry(
      timestamp: '2026-12-09T18:00:00.000',
      buildId: buildId,
      buildName: buildName,
      characterLabel: 'Warlock 2010 · …4821',
      result: result,
      equips: 1,
      moves: 0,
      backupOutcome: kApplyLogNoBackupOutcome,
    );
  }

  test('21 Applies leave exactly 20 entries and the oldest is gone', () async {
    final store = ApplyLogStore(root: root);
    for (var i = 0; i < 21; i++) {
      await store.append(sample(buildId: 'b-$i', buildName: 'Build $i'));
    }
    final all = await ApplyLogStore(root: root).loadAll();
    expect(all, hasLength(kApplyLogMaxEntries));
    expect(all.first.buildId, 'b-20');
    expect(all.last.buildId, 'b-1');
    expect(all.any((e) => e.buildId == 'b-0'), isFalse);
    final bakHits = await Directory(root.buildsDir)
        .list()
        .where((e) => e.path.contains('.bak-'))
        .length;
    expect(bakHits, 0);
  });

  test('corrupt log file is not overwritten (bytes unchanged)', () async {
    await Directory(root.buildsDir).create(recursive: true);
    final file = File(root.applyLogPath);
    const corrupt = '{not-json-apply-log';
    await file.writeAsString(corrupt);
    final before = await file.readAsBytes();
    final store = ApplyLogStore(root: root);
    await expectLater(
      store.loadAll(),
      throwsA(isA<ApplyLogStoreException>()),
    );
    await expectLater(
      store.append(sample(buildId: 'x')),
      throwsA(isA<ApplyLogStoreException>()),
    );
    expect(await file.readAsBytes(), before);
    expect(await file.readAsString(), corrupt);
  });

  test('unsupported schemaVersion is not overwritten', () async {
    await Directory(root.buildsDir).create(recursive: true);
    final file = File(root.applyLogPath);
    final payload = jsonEncode({
      'schemaVersion': 99,
      'entries': [],
    });
    await file.writeAsString(payload);
    final before = await file.readAsString();
    final store = ApplyLogStore(root: root);
    await expectLater(
      store.append(sample(buildId: 'x')),
      throwsA(isA<ApplyLogStoreException>()),
    );
    expect(await file.readAsString(), before);
  });

  test('logged JSON contains no instance ids or tokens', () async {
    final store = ApplyLogStore(root: root);
    await store.append(sample(buildId: 'safe-1'));
    final text = await File(root.applyLogPath).readAsString();
    expect(text.contains('instanceId'), isFalse);
    expect(text.contains('instance_id'), isFalse);
    expect(text.contains('accessToken'), isFalse);
    expect(text.contains('refreshToken'), isFalse);
    expect(text.contains('membershipId'), isFalse);
    expect(text.contains('"token"'), isFalse);
    final decoded = jsonDecode(text) as Map<String, dynamic>;
    final entries = decoded['entries'] as List<dynamic>;
    expect(entries, hasLength(1));
    final row = entries.single as Map<String, dynamic>;
    expect(row.keys.toSet(), {
      'timestamp',
      'buildId',
      'buildName',
      'characterLabel',
      'result',
      'equips',
      'moves',
      'backupOutcome',
    });
  });

  test('classifyApplyLogResult covers succeeded / partial / failed', () {
    expect(
      classifyApplyLogResult(appliedCount: 2, failedCount: 0),
      kApplyLogResultSucceeded,
    );
    expect(
      classifyApplyLogResult(appliedCount: 1, failedCount: 1),
      kApplyLogResultPartlySucceeded,
    );
    expect(
      classifyApplyLogResult(appliedCount: 0, failedCount: 2),
      kApplyLogResultFailed,
    );
    expect(
      classifyApplyLogResult(appliedCount: 0, failedCount: 0),
      isNot(kApplyLogResultSucceeded),
    );
  });

  test('applyProgressReachedWrites ignores inventory-gate failures only', () {
    const missing = 'Not in current inventory - re-import DIM CSV';
    const readFail = 'Could not read live inventory - try again';
    final gateOnly = ApplyToCharacterProgress(
      items: const [
        ApplyItemProgress(
          id: 'a',
          label: 'Helmet',
          state: ApplyItemState.failed,
          reason: missing,
        ),
      ],
      currentIndex: 0,
      total: 1,
      running: false,
      failedCount: 1,
    );
    expect(
      applyProgressReachedWrites(
        gateOnly,
        inventoryMissingReason: missing,
        inventoryReadFailedReason: readFail,
      ),
      isFalse,
    );
    final wrote = ApplyToCharacterProgress(
      items: const [
        ApplyItemProgress(
          id: 'a',
          label: 'Helmet',
          state: ApplyItemState.done,
        ),
      ],
      currentIndex: 0,
      total: 1,
      running: false,
      appliedCount: 1,
    );
    expect(
      applyProgressReachedWrites(
        wrote,
        inventoryMissingReason: missing,
        inventoryReadFailedReason: readFail,
      ),
      isTrue,
    );
  });

  test('store path is under StorageRoot builds/, not matrix', () {
    expect(
      root.applyLogPath,
      endsWith(
        '${Platform.pathSeparator}builds'
        '${Platform.pathSeparator}apply_log.json',
      ),
    );
    expect(root.applyLogPath.contains('warlock'), isFalse);
    expect(root.applyLogPath.contains('matrix'), isFalse);
  });

  test(
      'failed rename leaves apply_log.json bytes unchanged, removes tmp, '
      'and does not touch character_backups.json', () async {
    await Directory(root.buildsDir).create(recursive: true);
    final logFile = File(root.applyLogPath);
    final backupsFile = File(root.characterBackupsPath);
    final validLog = jsonEncode({
      'schemaVersion': kApplyLogSchemaVersion,
      'entries': [
        sample(buildId: 'seed-keep').toJson(),
      ],
    });
    const backupsSeed = '{"schemaVersion":1,"builds":[]}';
    await logFile.writeAsString(validLog);
    await backupsFile.writeAsString(backupsSeed);
    final logBefore = await logFile.readAsBytes();
    final backupsBefore = await backupsFile.readAsBytes();

    final store = ApplyLogStore(
      root: root,
      beforeRename: () async {
        throw StateError('forced rename failure');
      },
    );
    await expectLater(
      store.append(sample(buildId: 'must-not-land')),
      throwsA(isA<StateError>()),
    );

    expect(
      await logFile.readAsBytes(),
      logBefore,
      reason: 'failed rename must not replace apply_log.json',
    );
    expect(
      await File('${root.applyLogPath}.tmp').exists(),
      isFalse,
      reason: 'failed rename must delete the temp sibling',
    );
    expect(
      await backupsFile.exists(),
      isTrue,
      reason: 'sibling character_backups.json must remain',
    );
    expect(
      await backupsFile.readAsBytes(),
      backupsBefore,
      reason: 'character_backups.json bytes must be untouched',
    );
  });

  test(
      'append throws ApplyLogStoreException when file exceeds maxBytes '
      'and leaves bytes unchanged', () async {
    await Directory(root.buildsDir).create(recursive: true);
    final file = File(root.applyLogPath);
    // 40 bytes of opaque payload — larger than the tiny maxBytes below.
    final oversized = List.filled(40, 0x61); // 'a' * 40
    await file.writeAsBytes(oversized, flush: true);
    final before = await file.readAsBytes();
    expect(before.length, greaterThan(16));

    final store = ApplyLogStore(root: root, maxBytes: 16);
    await expectLater(
      store.append(sample(buildId: 'too-big')),
      throwsA(
        isA<ApplyLogStoreException>().having(
          (e) => e.message,
          'message',
          contains('exceeds size limit'),
        ),
      ),
    );
    expect(
      await file.readAsBytes(),
      before,
      reason: 'oversized apply_log.json must not be rewritten',
    );
    expect(
      await File('${root.applyLogPath}.tmp').exists(),
      isFalse,
      reason: 'size-cap reject must not leave a temp file',
    );
  });
}
