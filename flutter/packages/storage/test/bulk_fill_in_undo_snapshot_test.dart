import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:destiny2_storage/destiny2_storage.dart';
import 'package:test/test.dart';

void main() {
  group('BulkFillInUndoSnapshotStore', () {
    late Directory tempDir;
    late StorageRoot root;
    late BulkFillInUndoSnapshotStore store;

    setUp(() async {
      tempDir = await Directory.systemTemp.createTemp('bulk-fill-undo-');
      root = StorageRoot(basePath: tempDir.path);
      await root.ensureLayout();
      store = BulkFillInUndoSnapshotStore(root: root);
    });

    tearDown(() async {
      if (await tempDir.exists()) {
        await tempDir.delete(recursive: true);
      }
    });

    test('capture + restore is byte-equal for missing list and builds', () async {
      expect(await store.hasSnapshot(), isFalse);

      final missingLive = File(root.fillInMissingByBuildPath);
      await Directory(root.fillInCacheDir).create(recursive: true);
      final missingBytes = Uint8List.fromList(
        utf8.encode('{"schemaVersion":2,"builds":{"a":{"buildId":"a"}}}'),
      );
      await missingLive.writeAsBytes(missingBytes);

      final buildA = Uint8List.fromList(utf8.encode('{"id":"a","name":"A"}'));
      final buildB = Uint8List.fromList(utf8.encode('{"id":"b","name":"B"}'));
      await store.capture(
        buildBlobs: {'a': buildA, 'b': buildB},
      );

      expect(await store.hasSnapshot(), isTrue);

      // Mutate live files after snapshot.
      await missingLive.writeAsBytes(utf8.encode('{"mutated":true}'));
      final restored = await store.restore();

      expect(
        await missingLive.readAsBytes(),
        orderedEquals(missingBytes),
      );
      expect(restored['a'], orderedEquals(buildA));
      expect(restored['b'], orderedEquals(buildB));
      expect(restored.containsKey('c'), isFalse);
    });

    test('restore deletes live missing list when snapshot had none', () async {
      final buildA = Uint8List.fromList(utf8.encode('{"id":"a"}'));
      await store.capture(
        buildBlobs: {'a': buildA},
        copyLiveMissingList: false,
      );
      final live = File(root.fillInMissingByBuildPath);
      await Directory(root.fillInCacheDir).create(recursive: true);
      await live.writeAsBytes(utf8.encode('{"should":"go"}'));
      expect(await live.exists(), isTrue);

      await store.restore();
      expect(await live.exists(), isFalse);
    });
  });
}
