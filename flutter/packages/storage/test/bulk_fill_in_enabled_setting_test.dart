import 'dart:io';

import 'package:destiny2_storage/destiny2_storage.dart';
import 'package:path/path.dart' as p;
import 'package:test/test.dart';

void main() {
  group('BulkFillInEnabledSetting', () {
    late Directory tempDir;
    late StorageRoot root;
    late BulkFillInEnabledSetting setting;

    setUp(() async {
      tempDir = await Directory.systemTemp.createTemp('bulk-fill-enabled-');
      root = StorageRoot(basePath: tempDir.path);
      await root.ensureLayout();
      setting = BulkFillInEnabledSetting(root: root);
    });

    tearDown(() async {
      if (await tempDir.exists()) {
        await tempDir.delete(recursive: true);
      }
    });

    test('StorageRoot documents settings path segments', () {
      expect(
        root.bulkFillInEnabledSettingPath,
        p.join(tempDir.path, 'settings', 'bulk_fill_in_enabled.txt'),
      );
    });

    test('defaults OFF when file missing', () async {
      final missing = await setting.load();
      expect(missing, isFalse);
      expect(File(setting.settingPath).existsSync(), isFalse);
    });

    test('save round-trip 1/0 via atomic tmp+rename', () async {
      await setting.save(true);
      final on = await setting.load();
      expect(on, isTrue);
      expect(File(setting.settingPath).readAsStringSync(), '1');
      expect(File('${setting.settingPath}.tmp').existsSync(), isFalse);

      await setting.save(false);
      final off = await setting.load();
      expect(off, isFalse);
      expect(File(setting.settingPath).readAsStringSync(), '0');
      expect(
        File('${setting.settingPath}.tmp').existsSync(),
        isFalse,
        reason: 'tmp must be gone after successful off rename',
      );
    });

    test('failed rename leaves prior value intact', () async {
      await setting.save(true);
      final failing = BulkFillInEnabledSetting(
        root: root,
        beforeRename: () async {
          throw StateError('simulated rename failure');
        },
      );
      await expectLater(failing.save(false), throwsA(isA<StateError>()));
      final stillOn = await setting.load();
      expect(stillOn, isTrue);
      expect(
        File('${setting.settingPath}.tmp').existsSync(),
        isFalse,
        reason: 'failed rename must delete tmp without flipping value',
      );
    });
  });
}
