/// End-validation #3: New UI toggle works from both real Settings layouts.
library;

import 'dart:io';

import 'package:destiny2_windows_host/host_bootstrap.dart';
import 'package:destiny2_windows_host/settings/new_ui_enabled_controller.dart';
import 'package:destiny2_windows_host/settings/settings_page.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'support/ui_polish_golden_harness.dart';
import 'test_material_theme.dart';

Future<void> _pumpFrames(WidgetTester tester) async {
  await tester.pump();
  await tester.pump(const Duration(milliseconds: 50));
  await tester.pump(const Duration(milliseconds: 50));
}

Future<void> _flushIo(WidgetTester tester) async {
  await tester.runAsync(
    () => Future<void>.delayed(const Duration(milliseconds: 40)),
  );
}

Future<void> _waitUntil(
  WidgetTester tester,
  bool Function() ready, {
  required String label,
}) async {
  for (var i = 0; i < 50; i++) {
    if (ready()) return;
    await _flushIo(tester);
    await tester.pump();
  }
  fail('$label never became ready');
}

Future<String> _readSetting(WidgetTester tester, File file) async {
  final contents = await tester.runAsync(() async {
    if (!file.existsSync()) return '';
    return file.readAsStringSync();
  });
  return contents ?? '';
}

Finder _newUiSwitch() {
  return find.descendant(
    of: find.byKey(const Key('settings_new_ui_toggle')),
    matching: find.byType(Switch),
  );
}

/// Legacy Settings chrome is up (oauth card) and new layout is not.
void _expectLegacySettingsVisible() {
  expect(find.byKey(const Key('settings_oauth_card')), findsOneWidget);
  expect(find.byKey(const Key('new_ui_settings_page')), findsNothing);
}

/// New Settings chrome is up and legacy oauth card is gone.
void _expectNewSettingsVisible() {
  expect(find.byKey(const Key('new_ui_settings_page')), findsOneWidget);
  expect(find.byKey(const Key('settings_oauth_card')), findsNothing);
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  late Directory tempDir;
  late AppServices services;
  late NewUiEnabledController newUi;

  setUp(() async {
    tempDir = await Directory.systemTemp.createTemp('new_ui_toggle_');
    services = await openOfflineServices(tempDir);
    newUi = NewUiEnabledController(storageRoot: services.storageRoot);
  });

  tearDown(() async {
    newUi.dispose();
    await services.dispose();
    if (await tempDir.exists()) {
      await tempDir.delete(recursive: true);
    }
  });

  testWidgets(
    'New UI toggle from old and new Settings layouts persists setting file',
    (tester) async {
      await tester.binding.setSurfaceSize(const Size(1200, 2200));
      addTearDown(() => tester.binding.setSurfaceSize(null));

      final settingFile = File(services.storageRoot.newUiEnabledSettingPath);

      final armor = fakeDimArmor();
      final weapons = fakeDimWeapons();
      final matrix = fakeMatrixPath(services);
      addTearDown(armor.dispose);
      addTearDown(weapons.dispose);
      addTearDown(matrix.dispose);

      await tester.pumpWidget(
        MaterialApp(
          theme: testMaterialTheme(),
          home: SettingsPage(
            services: services,
            dimArmorImportController: armor,
            dimWeaponsImportController: weapons,
            warlockMatrixPathController: matrix,
            newUiEnabledController: newUi,
            themeMode: ThemeMode.dark,
            onThemeModeChanged: (_) {},
          ),
        ),
      );
      await _pumpFrames(tester);
      await _waitUntil(
        tester,
        () => !newUi.loading,
        label: 'NewUiEnabledController initial load',
      );
      await _pumpFrames(tester);

      expect(newUi.enabled, isFalse);
      _expectLegacySettingsVisible();

      // Tap the real legacy Settings Switch (not a stand-in, not setEnabled).
      final legacySwitch = _newUiSwitch();
      expect(legacySwitch, findsOneWidget);
      await tester.ensureVisible(legacySwitch);
      await tester.pump();
      await tester.tap(legacySwitch);
      await _waitUntil(
        tester,
        () => newUi.enabled,
        label: 'New UI enabled after legacy tap',
      );
      await _pumpFrames(tester);

      expect(await _readSetting(tester, settingFile), '1');
      _expectNewSettingsVisible();

      // Tap the real new-layout Switch to turn the preview off again.
      final newLayoutSwitch = _newUiSwitch();
      expect(newLayoutSwitch, findsOneWidget);
      await tester.ensureVisible(newLayoutSwitch);
      await tester.pump();
      await tester.tap(newLayoutSwitch);
      await _waitUntil(
        tester,
        () => !newUi.enabled,
        label: 'New UI disabled after new-layout tap',
      );
      await _pumpFrames(tester);

      expect(await _readSetting(tester, settingFile), '0');
      _expectLegacySettingsVisible();
    },
  );
}
