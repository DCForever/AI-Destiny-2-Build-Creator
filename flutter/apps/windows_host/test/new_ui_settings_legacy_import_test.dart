/// Follow-up #3: new Settings shows dry-run plan; Apply only when canApply.
library;

import 'dart:io';

import 'package:destiny2_bungie/destiny2_bungie.dart';
import 'package:destiny2_db/destiny2_db.dart';
import 'package:destiny2_storage/destiny2_storage.dart';
import 'package:destiny2_ui_flutter/destiny2_ui_flutter.dart';
import 'package:destiny2_windows_host/auth/browser_launcher.dart';
import 'package:destiny2_windows_host/auth/token_store.dart';
import 'package:destiny2_windows_host/auth/windows_oauth_session.dart';
import 'package:destiny2_windows_host/new_ui/settings/new_ui_settings_page.dart';
import 'package:destiny2_windows_host/new_ui/theme/new_ui_tokens.dart';
import 'package:destiny2_windows_host/settings/bulk_fill_in_enabled_controller.dart';
import 'package:destiny2_windows_host/settings/legacy_db_import_controller.dart';
import 'package:destiny2_windows_host/settings/new_ui_enabled_controller.dart';
import 'package:destiny2_windows_host/theme/flap_theme.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:path/path.dart' as p;
import 'package:sqlite3/sqlite3.dart';

class _MemNewUi implements NewUiEnabledSettingStore {
  bool value = true;
  @override
  String get settingPath => 'memory://new_ui_enabled.txt';
  @override
  Future<bool> load() async => value;
  @override
  Future<void> save(bool enabled) async => value = enabled;
}

class _MemBulk implements BulkFillInEnabledSettingStore {
  bool? value = false;
  @override
  String get settingPath => 'memory://bulk';
  @override
  Future<bool> load() async => value ?? false;
  @override
  Future<void> save(bool enabled) async => value = enabled;
}

void _seedLegacy(String path) {
  final db = sqlite3.open(path);
  try {
    db.execute('''
      CREATE TABLE users (
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        bungie_membership_id TEXT NOT NULL UNIQUE,
        membership_type INTEGER NOT NULL,
        display_name TEXT NOT NULL DEFAULT '',
        last_sync_at TEXT
      );
    ''');
    db.execute('''
      CREATE TABLE builds (
        id TEXT PRIMARY KEY,
        user_id INTEGER NOT NULL,
        name TEXT NOT NULL,
        class_name TEXT NOT NULL,
        subclass TEXT NOT NULL,
        created_at TEXT NOT NULL,
        updated_at TEXT NOT NULL
      );
    ''');
    db.execute(
      "INSERT INTO users (bungie_membership_id, membership_type) VALUES ('m1', 3)",
    );
    db.execute(
      "INSERT INTO builds (id, user_id, name, class_name, subclass, created_at, updated_at) "
      "VALUES ('b1', 1, 'B', 'Titan', 'Solar', 't', 't')",
    );
  } finally {
    db.close();
  }
}

Future<void> _waitNewUiLoaded(
  WidgetTester tester,
  NewUiEnabledController newUi,
) async {
  for (var i = 0; i < 40; i++) {
    if (!newUi.loading) return;
    await tester.runAsync(
      () => Future<void>.delayed(const Duration(milliseconds: 20)),
    );
    await tester.pump();
  }
  fail('NewUiEnabledController never finished loading');
}

Future<void> _pumpSettings(
  WidgetTester tester, {
  required LegacyDbImportController legacy,
  required NewUiEnabledController newUi,
  required BulkFillInEnabledController bulk,
  VoidCallback? onApply,
}) async {
  final session = WindowsOAuthSession(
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
  final base = buildFlapTheme(brightness: Brightness.dark);
  final flap = base.extension<FlapPalette>()!;
  await tester.binding.setSurfaceSize(const Size(1440, 1200));
  addTearDown(() => tester.binding.setSurfaceSize(null));

  await tester.pumpWidget(
    MaterialApp(
      theme: ThemeData(
        useMaterial3: true,
        brightness: Brightness.dark,
        colorScheme: base.colorScheme,
        extensions: <ThemeExtension<dynamic>>[flap, NewUiTokens.dark],
      ),
      home: Scaffold(
        body: NewUiSettingsPage(
          session: session,
          inventorySignedIn: false,
          inventoryLastSyncLabel: 'Never',
          inventorySyncing: false,
          onSyncInventory: () {},
          matrixPathLabel: '',
          matrixStatus: 'No path set',
          onChangeMatrixFile: () {},
          dimArmorStatus: 'not imported yet',
          dimWeaponsStatus: 'not imported yet',
          onImportDimArmorCsv: () {},
          onImportDimWeaponsCsv: () {},
          onImportLegacyDb: () {},
          legacyImport: legacy,
          onApplyLegacyDb: onApply ?? () {},
          bulkFillIn: bulk,
          newUi: newUi,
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
  await _waitNewUiLoaded(tester, newUi);
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  late Directory temp;
  late StorageRoot root;
  late LegacyDbImportController legacy;
  late NewUiEnabledController newUi;
  late BulkFillInEnabledController bulk;

  setUp(() async {
    temp = await Directory.systemTemp.createTemp('new_ui_legacy_');
    root = StorageRoot(basePath: temp.path);
    await root.ensureLayout();
    legacy = LegacyDbImportController(storageRoot: root);
    newUi = NewUiEnabledController(
      storageRoot: root,
      store: _MemNewUi(),
    );
    bulk = BulkFillInEnabledController(
      storageRoot: root,
      store: _MemBulk(),
    );
  });

  tearDown(() async {
    legacy.dispose();
    newUi.dispose();
    bulk.dispose();
    if (temp.existsSync()) {
      await temp.delete(recursive: true);
    }
  });

  testWidgets(
    'new Settings dry-run alone does not apply; Apply unavailable until canApply',
    (tester) async {
      final source = p.join(temp.path, 'legacy.db');
      _seedLegacy(source);

      var applyCalls = 0;
      await _pumpSettings(
        tester,
        legacy: legacy,
        newUi: newUi,
        bulk: bulk,
        onApply: () {
          applyCalls++;
        },
      );

      // Before dry-run: no plan, no Apply button.
      expect(find.byKey(const Key('legacy_db_import_plan_summary')), findsNothing);
      expect(find.byKey(const Key('legacy_db_import_apply')), findsNothing);
      expect(legacy.phase, LegacyDbImportPhase.idle);
      expect(File(root.appDbPath).existsSync(), isFalse);

      // Dry-run only (same as Import legacy DB after picker) — never auto-apply.
      legacy.setSourcePath(source);
      await tester.runAsync(legacy.dryRun);
      await tester.pump();

      expect(legacy.phase, LegacyDbImportPhase.dryRunReady);
      expect(legacy.canApply, isTrue);
      expect(find.byKey(const Key('legacy_db_import_plan_summary')), findsOneWidget);
      expect(find.byKey(const Key('legacy_db_import_apply')), findsOneWidget);
      // Negative: dry-run must not write the target DB or invoke Apply.
      expect(File(root.appDbPath).existsSync(), isFalse);
      expect(applyCalls, 0);
      expect(legacy.phase, isNot(LegacyDbImportPhase.applied));

      final apply = tester.widget<FilledButton>(
        find.byKey(const Key('legacy_db_import_apply')),
      );
      expect(apply.onPressed, isNotNull);
    },
    timeout: const Timeout(Duration(seconds: 45)),
  );

  testWidgets(
    'new Settings Apply stays disabled until confirm when target exists',
    (tester) async {
      final source = p.join(temp.path, 'legacy.db');
      _seedLegacy(source);

      // Existing platform DB (same shape as controller unit test).
      final existing = AppDatabase.file(root.appDbPath);
      await existing.customSelect('SELECT 1').get();
      await existing.close();

      await _pumpSettings(
        tester,
        legacy: legacy,
        newUi: newUi,
        bulk: bulk,
      );

      legacy.setSourcePath(source);
      await tester.runAsync(legacy.dryRun);
      await tester.pump();

      expect(legacy.hasSuccessfulDryRun, isTrue);
      expect(legacy.canApply, isFalse);
      expect(find.byKey(const Key('legacy_db_import_plan_summary')), findsOneWidget);
      expect(find.byKey(const Key('legacy_db_import_confirm')), findsOneWidget);
      final blocked = tester.widget<FilledButton>(
        find.byKey(const Key('legacy_db_import_apply')),
      );
      // Negative: Apply must stay unavailable until canApply (confirm).
      expect(blocked.onPressed, isNull);
      expect(legacy.phase, isNot(LegacyDbImportPhase.applied));

      legacy.setConfirmReplace(true);
      await tester.pump();
      expect(legacy.canApply, isTrue);
      final unlocked = tester.widget<FilledButton>(
        find.byKey(const Key('legacy_db_import_apply')),
      );
      expect(unlocked.onPressed, isNotNull);
    },
    timeout: const Timeout(Duration(seconds: 45)),
  );

  testWidgets(
    'new Settings shows DIM and matrix status text after imports (negative empty)',
    (tester) async {
      await _pumpSettings(
        tester,
        legacy: legacy,
        newUi: newUi,
        bulk: bulk,
      );
      expect(find.byKey(const Key('new_ui_dim_armor_status')), findsOneWidget);
      expect(find.byKey(const Key('new_ui_dim_weapons_status')), findsOneWidget);
      expect(find.byKey(const Key('new_ui_matrix_status')), findsOneWidget);
      expect(find.textContaining('DIM armor:'), findsOneWidget);
      expect(find.textContaining('DIM weapons:'), findsOneWidget);
      // Negative: status lines must not be blank placeholders only.
      expect(find.text('DIM armor: '), findsNothing);
    },
    timeout: const Timeout(Duration(seconds: 45)),
  );
}
