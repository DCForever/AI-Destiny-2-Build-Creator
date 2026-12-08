import 'dart:io';

import 'package:destiny2_bungie/destiny2_bungie.dart';
import 'package:destiny2_db/destiny2_db.dart';
import 'package:destiny2_manifest/destiny2_manifest.dart';
import 'package:destiny2_storage/destiny2_storage.dart';
import 'package:destiny2_windows_host/auth/browser_launcher.dart';
import 'package:destiny2_windows_host/auth/token_store.dart';
import 'package:destiny2_windows_host/auth/windows_oauth_session.dart';
import 'package:destiny2_windows_host/host_bootstrap.dart';
import 'package:destiny2_windows_host/settings/dim_csv_import_controller.dart';
import 'package:destiny2_windows_host/settings/inventory_sync_controller.dart';
import 'package:destiny2_windows_host/settings/settings_page.dart';
import 'package:destiny2_windows_host/settings/warlock_matrix_path_controller.dart';
import 'package:destiny2_windows_host/theme/flap_theme.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'test_material_theme.dart';

import 'inventory_sync_test_fakes.dart';

class _FakeRefresh implements ManifestRefreshApi {
  _FakeRefresh(
    this._status, {
    this.throwOnStatus = false,
    this.throwOnRefresh = false,
    this.refreshDelay = Duration.zero,
  });

  ManifestStatus _status;
  final bool throwOnStatus;
  final bool throwOnRefresh;
  final Duration refreshDelay;
  int refreshCalls = 0;

  void setStatus(ManifestStatus status) => _status = status;

  @override
  Future<bool> isStale() async => _status.isStale;

  @override
  Future<ManifestStatus> refresh({
    bool forceFullDownload = false,
    bool rebuildInIsolate = true,
  }) async {
    refreshCalls += 1;
    if (refreshDelay > Duration.zero) {
      await Future<void>.delayed(refreshDelay);
    }
    if (throwOnRefresh) {
      throw StateError('refresh failed');
    }
    return _status;
  }

  @override
  Future<ManifestStatus> status() async {
    if (throwOnStatus) {
      throw StateError('status failed');
    }
    return _status;
  }
}

/// Drain microtasks + frames without waiting on infinite animations.
Future<void> _pumpFrames(WidgetTester tester) async {
  await tester.pump();
  await tester.pump(const Duration(milliseconds: 50));
  await tester.pump(const Duration(milliseconds: 50));
  await tester.pump(const Duration(milliseconds: 50));
}

WindowsOAuthSession _emptySession() {
  return WindowsOAuthSession(
    clientId: 'test-client',
    redirectUri: kDefaultWindowsRedirectUri,
    tokenStore: MemoryTokenStore(),
    oauthClient: BungieOAuthClient(
      clientId: 'test-client',
      redirectUri: kDefaultWindowsRedirectUri,
      transport: (_) async => throw StateError('unused'),
    ),
    browserLauncher: FakeBrowserLauncher(),
  );
}

/// Fake DIM CSV controllers so Settings widget tests avoid dart:io on mount.
DimCsvImportController _fakeDimArmor() {
  return DimCsvImportController.forTest(
    kind: DimCsvImportKind.armor,
    cachePath: 'fill_in/dim_armor_inventory.csv',
    loadCache: () async => (count: null, error: 'no cached'),
    importFromPath: (_) async => (count: null, error: 'unused'),
  );
}

DimCsvImportController _fakeDimWeapons() {
  return DimCsvImportController.forTest(
    kind: DimCsvImportKind.weapons,
    cachePath: 'fill_in/dim_weapons_inventory.csv',
    loadCache: () async => (count: null, error: 'no cached'),
    importFromPath: (_) async => (count: null, error: 'unused'),
  );
}

WarlockMatrixPathController _fakeMatrixPath(AppServices services) {
  return WarlockMatrixPathController(
    storageRoot: services.storageRoot,
    environment: const {},
    setting: _MemoryMatrixPathSetting(),
  );
}

class _MemoryMatrixPathSetting implements WarlockMatrixPathSettingStore {
  String? _value;

  @override
  String get settingPath => 'memory://warlock_matrix_path.txt';

  @override
  Future<String?> load() async => _value;

  @override
  Future<void> save(String path) async {
    final trimmed = path.trim();
    _value = trimmed.isEmpty ? null : trimmed;
  }
}

Widget _settingsUnderTest(AppServices services) {
  final armor = _fakeDimArmor();
  final weapons = _fakeDimWeapons();
  final matrix = _fakeMatrixPath(services);
  addTearDown(armor.dispose);
  addTearDown(weapons.dispose);
  addTearDown(matrix.dispose);
  return SettingsPage(
    services: services,
    dimArmorImportController: armor,
    dimWeaponsImportController: weapons,
    warlockMatrixPathController: matrix,
  );
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  late Directory tempDir;
  late AppServices services;
  late _FakeRefresh refresh;

  setUp(() async {
    tempDir = await Directory.systemTemp.createTemp('dart023_settings_');
    final root = StorageRoot(basePath: tempDir.path);
    await root.ensureLayout();
    refresh = _FakeRefresh(
      const ManifestStatus(
        cachedVersion: 'v1',
        remoteVersion: 'v2',
        isStale: true,
        entityCache: EntityCacheMeta(
          manifestVersion: 'v1',
          builtAt: '2026-01-01T00:00:00.000Z',
          counts: {'weapons': 3, 'mods': 2},
        ),
      ),
    );
    final session = _emptySession();
    await session.restore();
    services = await HostBootstrap.open(
      storageRoot: root,
      database: AppDatabase.memory(),
      manifestRefresh: refresh,
      clientId: 'test-client',
      tokenStore: MemoryTokenStore(),
      browserLauncher: FakeBrowserLauncher(),
      oauthClient: BungieOAuthClient(
        clientId: 'test-client',
        redirectUri: kDefaultWindowsRedirectUri,
        transport: (_) async => throw StateError('unused'),
      ),
      profileClient: FakeProfileClient(),
    );
  });

  tearDown(() async {
    await services.dispose();
    if (tempDir.existsSync()) {
      await tempDir.delete(recursive: true);
    }
  });

  testWidgets('shows OAuth card + inventory sync + manifest status',
      (tester) async {
    // Tall surface so ListView builds account + inventory + matrix + DIM + manifest.
    await tester.binding.setSurfaceSize(const Size(800, 2800));
    addTearDown(() => tester.binding.setSurfaceSize(null));

    await tester.pumpWidget(
      MaterialApp(
        theme: testMaterialTheme(),
        home: _settingsUnderTest(services),
      ),
    );
    await _pumpFrames(tester);

    expect(find.byKey(const Key('oauth_account_card')), findsOneWidget);
    expect(find.byKey(const Key('oauth_sign_in')), findsOneWidget);
    expect(find.byKey(const Key('no_oauth_note')), findsNothing);
    // Toggle defaults OFF → old "Builds" header (not "Features").
    expect(find.text('Builds'), findsOneWidget);
    expect(find.text('Features'), findsNothing);
    expect(find.byKey(const Key('settings_bulk_fill_in_toggle')), findsOneWidget);
    expect(find.byKey(const Key('settings_new_ui_toggle')), findsOneWidget);
    expect(find.byKey(const Key('inventory_sync_card')), findsOneWidget);
    expect(find.byKey(const Key('inventory_sync_signed_out')), findsOneWidget);
    expect(
      find.byKey(const Key('settings_warlock_matrix_path_card')),
      findsOneWidget,
    );
    expect(
      find.byKey(const Key('settings_dim_armor_csv_import_card')),
      findsOneWidget,
    );
    expect(
      find.byKey(const Key('settings_dim_weapons_csv_import_card')),
      findsOneWidget,
    );
    expect(find.byKey(const Key('manifest_status_card')), findsOneWidget);
    expect(find.byKey(const Key('cached_version')), findsOneWidget);
    expect(find.text('v1'), findsWidgets);
    expect(find.text('v2'), findsOneWidget);
    expect(find.text('stale'), findsOneWidget);
    // DART-068 / GAP-UI-SETTINGS-01 readiness badge + store chips.
    expect(find.byKey(const Key('manifest_readiness_badge')), findsOneWidget);
    expect(find.text('STALE'), findsWidgets);
    expect(find.byKey(const Key('manifest_entity_count_chips')), findsOneWidget);
    expect(find.byKey(const Key('manifest_entity_chip_weapons')), findsOneWidget);
    expect(find.byKey(const Key('entity_cache')), findsOneWidget);
    expect(find.textContaining('5 entities'), findsOneWidget);
    // Populated entity cache → no empty warning (GAP-INV-06 / DART-053).
    expect(find.byKey(const Key('entity_cache_empty_warning')), findsNothing);
    expect(find.byKey(const Key('refresh_manifest')), findsOneWidget);
    expect(find.byKey(const Key('reload_status')), findsOneWidget);
  });


  testWidgets('missing cached version shows none without crash', (tester) async {
    await tester.binding.setSurfaceSize(const Size(800, 2400));
    addTearDown(() => tester.binding.setSurfaceSize(null));

    refresh.setStatus(
      const ManifestStatus(
        cachedVersion: null,
        remoteVersion: null,
        isStale: true,
        entityCache: null,
      ),
    );

    await tester.pumpWidget(
      MaterialApp(
        theme: testMaterialTheme(),
        home: _settingsUnderTest(services),
      ),
    );
    await _pumpFrames(tester);

    expect(find.text('none'), findsWidgets);
    expect(find.text('unknown'), findsOneWidget);
    expect(find.byKey(const Key('manifest_status_card')), findsOneWidget);
    expect(find.byKey(const Key('entity_cache_empty_warning')), findsOneWidget);
    expect(
      find.textContaining('not solely an inventory sync problem'),
      findsOneWidget,
    );
    expect(find.textContaining('Use Refresh manifest'), findsOneWidget);
    // DART-068: NOT DOWNLOADED when entityCache missing.
    expect(find.byKey(const Key('manifest_readiness_badge')), findsOneWidget);
    expect(find.text('NOT DOWNLOADED'), findsWidgets);
    // Scroll if needed — tall Settings stack with inventory chrome.
    await tester.scrollUntilVisible(
      find.byKey(const Key('refresh_manifest')),
      200,
      scrollable: find.byType(Scrollable).first,
    );
    expect(find.byKey(const Key('refresh_manifest')), findsOneWidget);
  });

  testWidgets('Refresh manifest calls API and shows success message',
      (tester) async {
    await tester.binding.setSurfaceSize(const Size(800, 2800));
    addTearDown(() => tester.binding.setSurfaceSize(null));

    refresh.setStatus(
      const ManifestStatus(
        cachedVersion: 'v2',
        remoteVersion: 'v2',
        isStale: false,
        entityCache: EntityCacheMeta(
          manifestVersion: 'v2',
          builtAt: '2026-01-02T00:00:00.000Z',
          counts: {'weapons': 10, 'mods': 4},
        ),
      ),
    );

    await tester.pumpWidget(
      MaterialApp(
        theme: testMaterialTheme(),
        home: _settingsUnderTest(services),
      ),
    );
    await _pumpFrames(tester);

    await tester.scrollUntilVisible(
      find.byKey(const Key('refresh_manifest')),
      200,
      scrollable: find.byType(Scrollable).first,
    );
    await tester.tap(find.byKey(const Key('refresh_manifest')));
    await _pumpFrames(tester);

    expect(refresh.refreshCalls, 1);
    await tester.scrollUntilVisible(
      find.byKey(const Key('manifest_refresh_message')),
      200,
      scrollable: find.byType(Scrollable).first,
    );
    expect(find.byKey(const Key('manifest_refresh_message')), findsOneWidget);
    expect(find.textContaining('Manifest refreshed'), findsOneWidget);
    expect(find.textContaining('14 entities'), findsOneWidget);
    expect(find.byKey(const Key('entity_cache_empty_warning')), findsNothing);
  });

  testWidgets('Refresh manifest surfaces refresh errors', (tester) async {
    await tester.binding.setSurfaceSize(const Size(800, 2800));
    addTearDown(() => tester.binding.setSurfaceSize(null));

    final session = _emptySession();
    await session.restore();
    final profile = FakeProfileClient();
    final failRefresh = _FakeRefresh(
      const ManifestStatus(
        cachedVersion: null,
        remoteVersion: null,
        isStale: true,
        entityCache: null,
      ),
      throwOnRefresh: true,
    );
    final errServices = AppServices(
      storageRoot: services.storageRoot,
      db: services.db,
      manifestRefresh: failRefresh,
      offlineCatalog: OfflineCatalog(storageRoot: services.storageRoot),
      oauthSession: session,
      profileClient: profile,
      inventorySync: InventorySyncController(
        db: services.db,
        session: session,
        profileClient: profile,
      ),
      writeClient: createMockWriteClient(),
    );

    await tester.pumpWidget(
      MaterialApp(
        theme: testMaterialTheme(),
        home: _settingsUnderTest(errServices),
      ),
    );
    await _pumpFrames(tester);

    await tester.scrollUntilVisible(
      find.byKey(const Key('refresh_manifest')),
      200,
      scrollable: find.byType(Scrollable).first,
    );
    await tester.tap(find.byKey(const Key('refresh_manifest')));
    await _pumpFrames(tester);

    expect(failRefresh.refreshCalls, 1);
    await tester.scrollUntilVisible(
      find.byKey(const Key('manifest_refresh_error')),
      200,
      scrollable: find.byType(Scrollable).first,
    );
    expect(find.byKey(const Key('manifest_refresh_error')), findsOneWidget);
    expect(find.textContaining('refresh failed'), findsOneWidget);
  });

  testWidgets('status error surfaces message', (tester) async {
    await tester.binding.setSurfaceSize(const Size(800, 2400));
    addTearDown(() => tester.binding.setSurfaceSize(null));

    // Reuse the single open DB (second NativeDatabase.memory can hang on some hosts).
    final session = _emptySession();
    await session.restore();
    final profile = FakeProfileClient();
    final errServices = AppServices(
      storageRoot: services.storageRoot,
      db: services.db,
      manifestRefresh: _FakeRefresh(
        const ManifestStatus(
          cachedVersion: null,
          remoteVersion: null,
          isStale: true,
          entityCache: null,
        ),
        throwOnStatus: true,
      ),
      offlineCatalog: OfflineCatalog(storageRoot: services.storageRoot),
      oauthSession: session,
      profileClient: profile,
      inventorySync: InventorySyncController(
        db: services.db,
        session: session,
        profileClient: profile,
      ),
      writeClient: createMockWriteClient(),
    );

    await tester.pumpWidget(
      MaterialApp(
        theme: testMaterialTheme(),
        home: _settingsUnderTest(errServices),
      ),
    );
    await _pumpFrames(tester);

    expect(find.byKey(const Key('status_error')), findsOneWidget);
    expect(find.byKey(const Key('status_error_text')), findsOneWidget);
    // Do not dispose errServices — it shares services.db closed in tearDown.
  });

  testWidgets(
    'entity_cache_empty_warning meets WCAG AA 4.5:1 in light theme',
    (tester) async {
      await tester.binding.setSurfaceSize(const Size(800, 2400));
      addTearDown(() => tester.binding.setSurfaceSize(null));

      refresh.setStatus(
        const ManifestStatus(
          cachedVersion: null,
          remoteVersion: null,
          isStale: true,
          entityCache: null,
        ),
      );

      final lightTheme = testMaterialTheme();
      await tester.pumpWidget(
        MaterialApp(
          theme: lightTheme,
          home: _settingsUnderTest(services),
        ),
      );
      await _pumpFrames(tester);

      final lightCard = tester.widget<Card>(
        find.byKey(const Key('entity_cache_empty_warning')),
      );
      final lightText = tester.widget<Text>(
        find.byKey(const Key('entity_cache_empty_warning_text')),
      );
      final lightScheme = lightTheme.colorScheme;
      expect(lightCard.color, equals(lightScheme.tertiaryContainer));
      expect(lightText.style?.color, equals(lightScheme.onTertiaryContainer));
      expect(
        _contrastRatio(
          lightScheme.onTertiaryContainer,
          lightScheme.tertiaryContainer,
        ),
        greaterThanOrEqualTo(4.5),
        reason: 'light onTertiaryContainer vs tertiaryContainer',
      );
    },
  );

  testWidgets(
    'entity_cache_empty_warning meets WCAG AA 4.5:1 in dark theme',
    (tester) async {
      await tester.binding.setSurfaceSize(const Size(800, 2400));
      addTearDown(() => tester.binding.setSurfaceSize(null));

      refresh.setStatus(
        const ManifestStatus(
          cachedVersion: null,
          remoteVersion: null,
          isStale: true,
          entityCache: null,
        ),
      );

      final darkTheme = buildFlapTheme(brightness: Brightness.dark)
          .copyWith(splashFactory: NoSplash.splashFactory);
      await tester.pumpWidget(
        MaterialApp(
          theme: darkTheme,
          home: _settingsUnderTest(services),
        ),
      );
      await _pumpFrames(tester);

      final darkCard = tester.widget<Card>(
        find.byKey(const Key('entity_cache_empty_warning')),
      );
      final darkText = tester.widget<Text>(
        find.byKey(const Key('entity_cache_empty_warning_text')),
      );
      final darkScheme = darkTheme.colorScheme;
      expect(darkCard.color, equals(darkScheme.tertiaryContainer));
      expect(darkText.style?.color, equals(darkScheme.onTertiaryContainer));
      expect(
        _contrastRatio(
          darkScheme.onTertiaryContainer,
          darkScheme.tertiaryContainer,
        ),
        greaterThanOrEqualTo(4.5),
        reason: 'dark onTertiaryContainer vs tertiaryContainer',
      );
    },
  );
}

/// WCAG relative-luminance contrast ratio (AA body text needs ≥ 4.5:1).
double _contrastRatio(Color foreground, Color background) {
  final a = foreground.computeLuminance();
  final b = background.computeLuminance();
  final lighter = a > b ? a : b;
  final darker = a > b ? b : a;
  return (lighter + 0.05) / (darker + 0.05);
}
