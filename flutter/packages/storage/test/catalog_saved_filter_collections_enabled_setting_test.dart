import 'dart:io';

import 'package:destiny2_storage/destiny2_storage.dart';
import 'package:path/path.dart' as p;
import 'package:test/test.dart';

void main() {
  group('CatalogSavedFilterCollectionsEnabledSetting', () {
    late Directory tempDir;
    late StorageRoot root;
    late CatalogSavedFilterCollectionsEnabledSetting setting;

    setUp(() async {
      tempDir = await Directory.systemTemp.createTemp(
        'catalog-saved-filters-enabled-',
      );
      root = StorageRoot(basePath: tempDir.path);
      await root.ensureLayout();
      setting = CatalogSavedFilterCollectionsEnabledSetting(root: root);
    });

    tearDown(() async {
      if (await tempDir.exists()) {
        await tempDir.delete(recursive: true);
      }
    });

    test('StorageRoot documents settings path segments', () {
      expect(
        root.catalogSavedFilterCollectionsEnabledSettingPath,
        p.join(
          tempDir.path,
          'settings',
          'catalog_saved_filter_collections_enabled.txt',
        ),
      );
      expect(
        kCatalogSavedFilterCollectionsFeatureFlag,
        'catalog_saved_filter_collections',
      );
      expect(kCatalogSavedFilterCollectionsEnabledDefault, isFalse);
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

    test('corrupt file loads OFF and is not rewritten', () async {
      final file = File(setting.settingPath);
      await file.parent.create(recursive: true);
      const corrupt = 'NOT_A_FLAG{{{';
      await file.writeAsString(corrupt);
      final before = await file.lastModified();

      final loaded = await setting.load();
      expect(loaded, isFalse);
      expect(
        await file.readAsString(),
        corrupt,
        reason: 'corrupt gate file must not be rewritten on load',
      );
      expect(await file.lastModified(), before);
    });

    test('failed rename leaves prior value intact', () async {
      await setting.save(true);
      final failing = CatalogSavedFilterCollectionsEnabledSetting(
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
