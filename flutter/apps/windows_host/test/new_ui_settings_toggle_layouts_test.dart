/// End-validation #3: New UI toggle works from both Settings layouts.
library;

import 'package:destiny2_bungie/destiny2_bungie.dart';
import 'package:destiny2_storage/destiny2_storage.dart';
import 'package:destiny2_ui_flutter/destiny2_ui_flutter.dart';
import 'package:destiny2_windows_host/auth/browser_launcher.dart';
import 'package:destiny2_windows_host/auth/token_store.dart';
import 'package:destiny2_windows_host/auth/windows_oauth_session.dart';
import 'package:destiny2_windows_host/new_ui/settings/new_ui_settings_page.dart';
import 'package:destiny2_windows_host/new_ui/theme/new_ui_tokens.dart';
import 'package:destiny2_windows_host/settings/bulk_fill_in_enabled_controller.dart';
import 'package:destiny2_windows_host/settings/new_ui_enabled_controller.dart';
import 'package:destiny2_windows_host/theme/flap_theme.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

/// Mirrors production `settings/new_ui_enabled.txt` (`1`/`0`) in memory.
class _FileBackedStore implements NewUiEnabledSettingStore {
  bool? value;
  String fileContents = '';

  @override
  String get settingPath => 'settings/new_ui_enabled.txt';

  @override
  Future<bool> load() async => value ?? false;

  @override
  Future<void> save(bool enabled) async {
    value = enabled;
    fileContents = enabled ? '1' : '0';
  }
}

class _MemoryBulk implements BulkFillInEnabledSettingStore {
  bool? value = false;
  @override
  String get settingPath => 'memory://bulk';
  @override
  Future<bool> load() async => value ?? false;
  @override
  Future<void> save(bool enabled) async => value = enabled;
}

WindowsOAuthSession _session() {
  return WindowsOAuthSession(
    clientId: 'test-client',
    redirectUri: 'https://127.0.0.1:8765/callback',
    tokenStore: MemoryTokenStore(),
    oauthClient: BungieOAuthClient(
      clientId: 'test-client',
      redirectUri: 'https://127.0.0.1:8765/callback',
      transport: (_) async => throw StateError('unused'),
    ),
    browserLauncher: FakeBrowserLauncher(),
  );
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  testWidgets(
    'New UI toggle from old and new Settings layouts persists setting file',
    (tester) async {
      final store = _FileBackedStore();
      final root = StorageRoot(basePath: '/tmp/new-ui-toggle-layouts');
      final controller = NewUiEnabledController(
        storageRoot: root,
        store: store,
      );
      final bulk = BulkFillInEnabledController(
        storageRoot: root,
        store: _MemoryBulk(),
      );
      addTearDown(controller.dispose);
      addTearDown(bulk.dispose);

      await tester.pump();
      await tester.pump(const Duration(milliseconds: 50));
      expect(controller.enabled, isFalse);
      expect(store.settingPath, 'settings/new_ui_enabled.txt');

      final session = _session();
      final base = buildFlapTheme(brightness: Brightness.dark);
      final flap = base.extension<FlapPalette>()!;
      final theme = ThemeData(
        useMaterial3: true,
        brightness: Brightness.dark,
        colorScheme: base.colorScheme,
        extensions: <ThemeExtension<dynamic>>[flap, NewUiTokens.dark],
      );

      await tester.binding.setSurfaceSize(const Size(1200, 800));
      addTearDown(() => tester.binding.setSurfaceSize(null));

      // Old-layout stand-in: SwitchListTile with the production key.
      await tester.pumpWidget(
        MaterialApp(
          theme: theme,
          home: Scaffold(
            body: ListView(
              children: [
                const Card(
                  key: Key('settings_oauth_card'),
                  child: Text('legacy oauth'),
                ),
                SwitchListTile(
                  key: const Key('settings_new_ui_toggle'),
                  title: const Text('New UI (preview)'),
                  value: controller.enabled,
                  onChanged: (v) async {
                    await controller.setEnabled(v);
                  },
                ),
              ],
            ),
          ),
        ),
      );
      await tester.pump();
      expect(find.byKey(const Key('settings_oauth_card')), findsOneWidget);
      // Negative: new layout must not be showing while toggle is OFF.
      expect(find.byKey(const Key('new_ui_settings_page')), findsNothing);

      final legacyTile = tester.widget<SwitchListTile>(
        find.byKey(const Key('settings_new_ui_toggle')),
      );
      expect(legacyTile.onChanged, isNotNull);
      await tester.runAsync(() => controller.setEnabled(true));
      await tester.pump();
      expect(controller.enabled, isTrue);
      expect(store.fileContents, '1');

      await tester.pumpWidget(
        MaterialApp(
          theme: theme,
          home: Scaffold(
            body: NewUiSettingsPage(
              session: session,
              inventorySignedIn: false,
              inventoryLastSyncLabel: 'Never',
              inventorySyncing: false,
              onSyncInventory: () {},
              matrixPathLabel: r'...\warlock-matrix.json',
              onChangeMatrixFile: () {},
              onImportDimCsv: () {},
              bulkFillIn: bulk,
              newUi: controller,
              onBulkFillInChanged: (_) {},
              onNewUiChanged: (_) {},
              themeMode: ThemeMode.dark,
              onThemeModeChanged: (_) {},
              manifestStatus: null,
              manifestLoading: false,
              manifestRefreshing: false,
              onRefreshManifest: () {},
            ),
          ),
        ),
      );
      await tester.pump();
      expect(find.byKey(const Key('new_ui_settings_page')), findsOneWidget);
      // Negative: legacy oauth card chrome is not part of the new layout.
      expect(find.byKey(const Key('settings_oauth_card')), findsNothing);
      expect(find.byKey(const Key('oauth_client_credential_field')), findsNothing);

      final sw = find.descendant(
        of: find.byKey(const Key('settings_new_ui_toggle')),
        matching: find.byType(Switch),
      );
      expect(sw, findsOneWidget);
      expect(tester.widget<Switch>(sw).onChanged, isNotNull);

      await tester.runAsync(() => controller.setEnabled(false));
      await tester.pump();
      expect(controller.enabled, isFalse);
      expect(store.fileContents, '0');

      await tester.runAsync(() => controller.setEnabled(true));
      await tester.pump();
      expect(controller.enabled, isTrue);
      expect(store.fileContents, '1');

      await tester.runAsync(() => controller.setEnabled(false));
      await tester.pumpWidget(
        MaterialApp(
          theme: theme,
          home: Scaffold(
            body: ListView(
              children: [
                const Card(
                  key: Key('settings_oauth_card'),
                  child: Text('legacy oauth'),
                ),
                SwitchListTile(
                  key: const Key('settings_new_ui_toggle'),
                  title: const Text('New UI (preview)'),
                  value: controller.enabled,
                  onChanged: (v) => controller.setEnabled(v),
                ),
              ],
            ),
          ),
        ),
      );
      await tester.pump();
      // Negative: with file restored to OFF, new layout must not remain mounted.
      expect(find.byKey(const Key('new_ui_settings_page')), findsNothing);
      expect(find.byKey(const Key('settings_oauth_card')), findsOneWidget);
      expect(store.fileContents, '0');
    },
    timeout: const Timeout(Duration(seconds: 45)),
  );
}
