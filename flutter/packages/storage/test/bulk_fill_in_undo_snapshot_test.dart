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
      expect(await store.hasSnapshot(), isTrue);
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
      // Prior live snapshot must survive; staging .new may remain incomplete.
      expect(await store.hasSnapshot(), isTrue);
      expect(
        await File(store.manifestPath).readAsBytes(),
        orderedEquals(firstManifest),
      );
      expect(
        await File(store.buildSnapshotPath('a')).readAsBytes(),
        orderedEquals(buildA),
      );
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
      expect(await livePath.exists(), isTrue);

      final blobs = await store.restorePlansAndBuilds(fillInStore: fillIn);
      expect(blobs['a'], orderedEquals(buildA));
      expect(blobs['b'], orderedEquals(buildB));
      expect(blobs.containsKey('c'), isFalse);

      final restoredA = await fillIn.loadForBuild('a');
      final restoredB = await fillIn.loadForBuild('b');
      final restoredC = await fillIn.loadForBuild('c');
      expect(restoredA, isNot(equals(null)));
      expect(restoredB, isNot(equals(null)));
      expect(restoredC, isNot(equals(null)));
      expect(encodeFillInPlanSnapshot(restoredA!), orderedEquals(priorA));
      expect(encodeFillInPlanSnapshot(restoredB!), orderedEquals(priorB));
      expect(encodeFillInPlanSnapshot(restoredC!), orderedEquals(cBefore));
      expect(await livePath.exists(), isTrue);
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
      expect(await livePath.exists(), isTrue);

      await store.restorePlansAndBuilds(fillInStore: fillIn);

      expect(await fillIn.loadForBuild('a'), isNull);
      expect(await fillIn.loadForBuild('b'), isNull);
      final restoredC = await fillIn.loadForBuild('c');
      expect(restoredC, isNot(equals(null)));
      expect(encodeFillInPlanSnapshot(restoredC!), orderedEquals(cBefore));
      expect(await livePath.exists(), isTrue);
    });
  });
}
