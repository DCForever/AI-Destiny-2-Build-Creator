import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:destiny2_storage/destiny2_storage.dart';
import 'package:test/test.dart';

FillInSavedBuildPlan _plan(String id, List<String> missing) {
  return FillInSavedBuildPlan(buildId: id, missing: missing);
}

void main() {
  group('BulkFillInUndoSnapshotStore', () {
    late Directory tempDir;
    late StorageRoot root;
    late BulkFillInUndoSnapshotStore store;
    late FillInMissingListStore fillIn;

    setUp(() async {
      tempDir = await Directory.systemTemp.createTemp('bulk-fill-undo-');
      root = StorageRoot(basePath: tempDir.path);
      await root.ensureLayout();
      store = BulkFillInUndoSnapshotStore(root: root);
      fillIn = FillInMissingListStore(root: root);
    });

    tearDown(() async {
      if (await tempDir.exists()) {
        await tempDir.delete(recursive: true);
      }
    });

    test('safe build id rejects traversal and separators', () {
      expect(isBulkFillInSafeBuildId('../x'), isFalse);
      expect(isBulkFillInSafeBuildId(r'a\b'), isFalse);
      expect(isBulkFillInSafeBuildId('a/b'), isFalse);
      expect(isBulkFillInSafeBuildId('ok_id-1.2'), isTrue);
      expect(
        () => store.capture(
          buildBlobs: {
            '../x': Uint8List.fromList(utf8.encode('{}')),
          },
          priorPlanBlobs: const {},
        ),
        throwsA(isA<BulkFillInUndoSnapshotException>()),
      );
      expect(
        () => store.capture(
          buildBlobs: {
            r'a\b': Uint8List.fromList(utf8.encode('{}')),
          },
          priorPlanBlobs: const {},
        ),
        throwsA(isA<BulkFillInUndoSnapshotException>()),
      );
    });

    test('capture writes staging .new then swaps; failed capture keeps prior',
        () async {
      final buildA = Uint8List.fromList(utf8.encode('{"id":"a","v":1}'));
      await store.capture(
        buildBlobs: {'a': buildA},
        priorPlanBlobs: {'a': null},
      );
      final capturedOk = await store.hasSnapshot();
      expect(capturedOk, equals(true));
      final firstManifest = await File(store.manifestPath).readAsBytes();

      final failing = BulkFillInUndoSnapshotStore(
        root: root,
        beforeRename: () async {
          throw StateError('inject mid-capture failure');
        },
      );
      await expectLater(
        failing.capture(
          buildBlobs: {
            'a': Uint8List.fromList(utf8.encode('{"id":"a","v":2}')),
          },
          priorPlanBlobs: {'a': null},
        ),
        throwsA(isA<StateError>()),
      );
      // Mid-staging failure (before live swap) keeps prior live snapshot.
      final survivedFail = await store.hasSnapshot();
      expect(survivedFail, isNot(equals(false)));
      expect(
        await File(store.manifestPath).readAsBytes(),
        orderedEquals(firstManifest),
      );
      expect(
        await File(store.buildSnapshotPath('a')).readAsBytes(),
        orderedEquals(buildA),
      );
    });

    test('staging swap failure restores .old back to live', () async {
      final buildA = Uint8List.fromList(utf8.encode('{"id":"a","v":1}'));
      await store.capture(
        buildBlobs: {'a': buildA},
        priorPlanBlobs: {'a': null},
      );
      final firstManifest = await File(store.manifestPath).readAsBytes();

      final swapFail = BulkFillInUndoSnapshotStore(
        root: root,
        beforeStagingSwap: () async {
          throw StateError('inject staging→live rename failure');
        },
      );
      await expectLater(
        swapFail.capture(
          buildBlobs: {
            'a': Uint8List.fromList(utf8.encode('{"id":"a","v":2}')),
          },
          priorPlanBlobs: {'a': null},
        ),
        throwsA(isA<StateError>()),
      );
      final restoredLive = await store.hasSnapshot();
      expect(restoredLive, equals(true));
      expect(
        await File(store.manifestPath).readAsBytes(),
        orderedEquals(firstManifest),
      );
      expect(await Directory(store.snapshotDir).exists(), equals(true));
      expect(await Directory('${store.snapshotDir}.old').exists(), isFalse);
    });

    test('invalidate clears live snapshot so hasSnapshot is false', () async {
      await store.capture(
        buildBlobs: {
          'a': Uint8List.fromList(utf8.encode('{"id":"a"}')),
        },
        priorPlanBlobs: {'a': null},
      );
      expect(await store.hasSnapshot(), equals(true));
      await store.invalidate();
      final afterInvalidate = await store.hasSnapshot();
      expect(afterInvalidate, equals(false));
    });

    test('atomic write uses unique tmp stamp (not bare .tmp)', () async {
      final seen = <String>[];
      final watched = BulkFillInUndoSnapshotStore(
        root: root,
        beforeRename: () async {
          final staging = Directory(store.stagingDir);
          if (await staging.exists()) {
            await for (final e in staging.list(recursive: true)) {
              if (e is File && e.path.contains('.tmp')) {
                seen.add(e.path);
              }
            }
          }
        },
      );
      await watched.capture(
        buildBlobs: {
          'a': Uint8List.fromList(utf8.encode('{"id":"a"}')),
        },
        priorPlanBlobs: {'a': null},
      );
      expect(seen, isNot(isEmpty));
      for (final path in seen) {
        expect(path.endsWith('.tmp'), isTrue);
        expect(path.endsWith('.json.tmp'), isFalse);
        expect(RegExp(r'\.\d+-\d+\.tmp$').hasMatch(path), isTrue);
      }
    });

    test(
        'scoped undo restores A/B priors and leaves C byte-equal; never deletes live file',
        () async {
      await fillIn.saveBuildPlan(_plan('a', const ['Helmet']));
      await fillIn.saveBuildPlan(_plan('b', const ['Arms']));
      final priorA = encodeFillInPlanSnapshot(
        (await fillIn.loadForBuild('a'))!,
      );
      final priorB = encodeFillInPlanSnapshot(
        (await fillIn.loadForBuild('b'))!,
      );

      final buildA = Uint8List.fromList(utf8.encode('{"id":"a","name":"A"}'));
      final buildB = Uint8List.fromList(utf8.encode('{"id":"b","name":"B"}'));
      await store.capture(
        buildBlobs: {'a': buildA, 'b': buildB},
        priorPlanBlobs: {'a': priorA, 'b': priorB},
      );

      // Bulk mutates A/B and an out-of-scope write creates C.
      await fillIn.saveBuildPlan(_plan('a', const ['MUTATED_A']));
      await fillIn.saveBuildPlan(_plan('b', const ['MUTATED_B']));
      await fillIn.saveBuildPlan(_plan('c', const ['Chest']));
      final cBefore = encodeFillInPlanSnapshot(
        (await fillIn.loadForBuild('c'))!,
      );
      final livePath = File(root.fillInMissingByBuildPath);
      final liveBeforeRestore = await livePath.exists();
      expect(liveBeforeRestore, equals(true));

      final blobs = await store.restorePlansAndBuilds(fillInStore: fillIn);
      expect(blobs['a'], orderedEquals(buildA));
      expect(blobs['b'], orderedEquals(buildB));
      expect(blobs.containsKey('c'), isFalse);

      final restoredA = await fillIn.loadForBuild('a');
      final restoredB = await fillIn.loadForBuild('b');
      final planCAfterScopedUndo = await fillIn.loadForBuild('c');
      expect(restoredA, isNot(equals(null)));
      expect(restoredB, isNot(equals(null)));
      expect(planCAfterScopedUndo?.missing, equals(const ['Chest']));
      expect(encodeFillInPlanSnapshot(restoredA!), orderedEquals(priorA));
      expect(encodeFillInPlanSnapshot(restoredB!), orderedEquals(priorB));
      expect(
        encodeFillInPlanSnapshot(planCAfterScopedUndo!),
        orderedEquals(cBefore),
      );
      final liveAfterScopedUndo = await livePath.exists();
      expect(liveAfterScopedUndo, isNot(equals(false)));
      // Negative: mutated A text must not remain.
      expect(
        jsonDecode(utf8.decode(await livePath.readAsBytes()))
            .toString()
            .contains('MUTATED_A'),
        isFalse,
      );
    });

    test(
        'scoped undo with no prior file clears A/B only; live file survives with C',
        () async {
      expect(await File(root.fillInMissingByBuildPath).exists(), isFalse);

      final buildA = Uint8List.fromList(utf8.encode('{"id":"a"}'));
      final buildB = Uint8List.fromList(utf8.encode('{"id":"b"}'));
      await store.capture(
        buildBlobs: {'a': buildA, 'b': buildB},
        priorPlanBlobs: {'a': null, 'b': null},
      );

      await fillIn.saveBuildPlan(_plan('a', const ['Helmet']));
      await fillIn.saveBuildPlan(_plan('b', const ['Arms']));
      await fillIn.saveBuildPlan(_plan('c', const ['Chest']));
      final cBefore = encodeFillInPlanSnapshot(
        (await fillIn.loadForBuild('c'))!,
      );
      final livePath = File(root.fillInMissingByBuildPath);
      final liveWithAbc = await livePath.exists();
      expect(liveWithAbc, equals(true));

      await store.restorePlansAndBuilds(fillInStore: fillIn);

      expect(await fillIn.loadForBuild('a'), isNull);
      expect(await fillIn.loadForBuild('b'), isNull);
      final planCAfterClearAb = await fillIn.loadForBuild('c');
      expect(planCAfterClearAb?.missing, equals(const ['Chest']));
      expect(
        encodeFillInPlanSnapshot(planCAfterClearAb!),
        orderedEquals(cBefore),
      );
      final liveSurvivedClear = await livePath.exists();
      expect(liveSurvivedClear, isNot(equals(false)));
    });
  });
}
