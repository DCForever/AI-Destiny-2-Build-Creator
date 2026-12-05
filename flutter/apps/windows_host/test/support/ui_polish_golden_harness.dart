/// Shared harness for UI polish golden baselines (fixture data only).
///
/// Determinism for Linux `flutter_tester` / CI:
/// - fixed surface size + devicePixelRatio 1.0
/// - no HTTP (Image.network → error fallback)
/// - google_fonts runtime fetch off; Theme text forced to Ahem (flutter_test
///   default) so Inter/JetBrains/Orbitron asset races cannot drift pixels
/// - NoSplash; shadows disabled during compare
library;

import 'dart:io';

import 'package:destiny2_bungie/destiny2_bungie.dart';
import 'package:destiny2_db/destiny2_db.dart';
import 'package:destiny2_manifest/destiny2_manifest.dart';
import 'package:destiny2_storage/destiny2_storage.dart';
import 'package:destiny2_windows_host/auth/browser_launcher.dart';
import 'package:destiny2_windows_host/auth/token_store.dart';
import 'package:destiny2_windows_host/builds_mock/builds_mock_controller.dart';
import 'package:destiny2_windows_host/builds_mock/builds_mock_page.dart';
import 'package:destiny2_windows_host/catalog/catalog_page.dart';
import 'package:destiny2_windows_host/host_bootstrap.dart';
import 'package:destiny2_windows_host/sets/sets_library_page.dart';
import 'package:destiny2_windows_host/settings/dim_csv_import_controller.dart';
import 'package:destiny2_windows_host/settings/settings_page.dart';
import 'package:destiny2_windows_host/settings/warlock_matrix_path_controller.dart';
import 'package:destiny2_windows_host/theme/flap_theme.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:google_fonts/google_fonts.dart';

import '../inventory_sync_test_fakes.dart';

/// Desktop baseline size for polish goldens.
const Size kUiPolishDesktop = Size(1280, 800);

/// Narrow desktop / constrained pane size.
const Size kUiPolishNarrow = Size(720, 800);

/// Golden root under the windows_host test tree.
const String kUiPolishGoldenDir = 'goldens/ui_polish';

class FakeManifestRefresh implements ManifestRefreshApi {
  FakeManifestRefresh([this._status = _ready]);

  static const _ready = ManifestStatus(
    cachedVersion: 'ui-polish-fixture-v1',
    remoteVersion: 'ui-polish-fixture-v1',
    isStale: false,
    entityCache: null,
  );

  ManifestStatus _status;

  @override
  Future<bool> isStale() async => _status.isStale;

  @override
  Future<ManifestStatus> refresh({
    bool forceFullDownload = false,
    bool rebuildInIsolate = true,
  }) async =>
      _status;

  @override
  Future<ManifestStatus> status() async => _status;
}

/// Catalog rows — synthetic names only (no personal inventory).
const List<CatalogItem> kUiPolishCatalogItems = <CatalogItem>[
  CatalogItem(
    hash: 9001,
    name: 'Fixture Edge Transit',
    slot: 'Energy',
    element: 'Void',
    ammo: 'Special',
    itemTypeName: 'Grenade Launcher',
    isExotic: false,
  ),
  CatalogItem(
    hash: 9002,
    name: 'Fixture Sunshot',
    slot: 'Energy',
    element: 'Solar',
    ammo: 'Primary',
    itemTypeName: 'Hand Cannon',
    isExotic: true,
  ),
  CatalogItem(
    hash: 9003,
    name: 'Fixture Arc Logic',
    slot: 'Energy',
    element: 'Arc',
    ammo: 'Primary',
    itemTypeName: 'Auto Rifle',
    isExotic: false,
  ),
];

TextTheme _ahemTextTheme(TextTheme base) {
  TextStyle ahem(TextStyle? s) => (s ?? const TextStyle()).copyWith(
        fontFamily: 'Ahem',
        fontFamilyFallback: const <String>[],
      );
  return TextTheme(
    displayLarge: ahem(base.displayLarge),
    displayMedium: ahem(base.displayMedium),
    displaySmall: ahem(base.displaySmall),
    headlineLarge: ahem(base.headlineLarge),
    headlineMedium: ahem(base.headlineMedium),
    headlineSmall: ahem(base.headlineSmall),
    titleLarge: ahem(base.titleLarge),
    titleMedium: ahem(base.titleMedium),
    titleSmall: ahem(base.titleSmall),
    bodyLarge: ahem(base.bodyLarge),
    bodyMedium: ahem(base.bodyMedium),
    bodySmall: ahem(base.bodySmall),
    labelLarge: ahem(base.labelLarge),
    labelMedium: ahem(base.labelMedium),
    labelSmall: ahem(base.labelSmall),
  );
}

/// Theme keeps FlapPalette/colors from production; text faces are Ahem.
ThemeData uiPolishGoldenTheme({Brightness brightness = Brightness.light}) {
  final base = buildFlapTheme(brightness: brightness);
  return base.copyWith(
    textTheme: _ahemTextTheme(base.textTheme),
    primaryTextTheme: _ahemTextTheme(base.primaryTextTheme),
    splashFactory: NoSplash.splashFactory,
  );
}

/// Hide google_fonts TTFs so neonMono/neonBody fall back to Ahem.
/// (Image.network is already non-live under TestWidgetsFlutterBinding → 400.)
class _AhemAssetBundle extends CachingAssetBundle {
  _AhemAssetBundle(this._parent);

  final AssetBundle _parent;

  static bool _isCustomFontAsset(String key) {
    final lower = key.toLowerCase();
    return lower.contains('google_fonts') ||
        lower.contains('inter-') ||
        lower.contains('jetbrains') ||
        lower.contains('orbitron');
  }

  @override
  Future<ByteData> load(String key) {
    if (_isCustomFontAsset(key)) {
      return Future.error(
        FlutterError('ui-polish goldens: custom font asset omitted ($key)'),
      );
    }
    return _parent.load(key);
  }
}

Future<void> configureUiPolishGoldens() async {
  TestWidgetsFlutterBinding.ensureInitialized();
  GoogleFonts.config.allowRuntimeFetching = false;
}

Future<void> pumpFrames(WidgetTester tester) async {
  await tester.pump();
  await tester.pump(const Duration(milliseconds: 50));
  await tester.pump(const Duration(milliseconds: 50));
  await tester.pump(const Duration(milliseconds: 50));
}

/// Extra frames before golden compare (asset decode; no network).
Future<void> settleForGolden(WidgetTester tester) async {
  await pumpFrames(tester);
  await tester.pump(const Duration(milliseconds: 100));
  await tester.pump(const Duration(milliseconds: 100));
  await tester.pump(const Duration(milliseconds: 100));
}

Future<void> bindGoldenSurface(WidgetTester tester, Size size) async {
  final view = tester.view;
  view.physicalSize = size;
  view.devicePixelRatio = 1.0;
  addTearDown(view.resetPhysicalSize);
  addTearDown(view.resetDevicePixelRatio);
  await tester.binding.setSurfaceSize(size);
  addTearDown(() => tester.binding.setSurfaceSize(null));
}

Widget goldenApp({
  required Size size,
  required Widget home,
}) {
  return DefaultAssetBundle(
    bundle: _AhemAssetBundle(rootBundle),
    child: MaterialApp(
      debugShowCheckedModeBanner: false,
      theme: uiPolishGoldenTheme(),
      home: MediaQuery(
        data: MediaQueryData(size: size, devicePixelRatio: 1.0),
        child: home,
      ),
    ),
  );
}

Future<Directory> createTempStorage() async {
  final dir = await Directory.systemTemp.createTemp('ui_polish_');
  return dir;
}

Future<AppServices> openOfflineServices(Directory tempDir) async {
  final root = StorageRoot(basePath: tempDir.path);
  await root.ensureLayout();
  return HostBootstrap.open(
    storageRoot: root,
    database: AppDatabase.memory(),
    manifestRefresh: FakeManifestRefresh(),
    offlineCatalog: OfflineCatalog.preloaded(
      storageRoot: root,
      items: kUiPolishCatalogItems,
      version: 'ui-polish-fixture-v1',
    ),
    clientId: 'ui-polish-test-client',
    tokenStore: MemoryTokenStore(),
    browserLauncher: FakeBrowserLauncher(),
    profileClient: FakeProfileClient(),
  );
}

DimCsvImportController fakeDimArmor() {
  return DimCsvImportController.forTest(
    kind: DimCsvImportKind.armor,
    cachePath: 'fill_in/dim_armor_inventory.csv',
    loadCache: () async => (count: null, error: 'no cached'),
    importFromPath: (_) async => (count: null, error: 'unused'),
  );
}

DimCsvImportController fakeDimWeapons() {
  return DimCsvImportController.forTest(
    kind: DimCsvImportKind.weapons,
    cachePath: 'fill_in/dim_weapons_inventory.csv',
    loadCache: () async => (count: null, error: 'no cached'),
    importFromPath: (_) async => (count: null, error: 'unused'),
  );
}

WarlockMatrixPathController fakeMatrixPath(AppServices services) {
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

/// Collect overflow errors without failing the test (flow audit helper).
List<FlutterErrorDetails> installOverflowSoftFail() {
  final overflows = <FlutterErrorDetails>[];
  final previous = FlutterError.onError;
  FlutterError.onError = (details) {
    final text = details.toString();
    if (text.contains('overflowed') || text.contains('OVERFLOWING')) {
      overflows.add(details);
      return;
    }
    previous?.call(details);
  };
  addTearDown(() => FlutterError.onError = previous);
  return overflows;
}

Future<void> expectGolden(
  WidgetTester tester,
  Finder finder,
  String name,
) async {
  final previousShadows = debugDisableShadows;
  debugDisableShadows = true;
  addTearDown(() => debugDisableShadows = previousShadows);
  await expectLater(
    finder,
    matchesGoldenFile('$kUiPolishGoldenDir/$name.png'),
  );
}

Future<void> pumpCatalogPage(
  WidgetTester tester, {
  required AppServices services,
  required Size size,
}) async {
  await bindGoldenSurface(tester, size);
  await tester.pumpWidget(
    goldenApp(
      size: size,
      home: Scaffold(
        body: CatalogPage(
          key: const Key('catalog_page'),
          services: services,
        ),
      ),
    ),
  );
  await pumpFrames(tester);
}

Future<void> pumpSetsPage(
  WidgetTester tester, {
  required AppServices services,
  required Size size,
}) async {
  await bindGoldenSurface(tester, size);
  await tester.pumpWidget(
    goldenApp(
      size: size,
      home: Scaffold(
        body: SetsLibraryPage(
          key: const Key('sets_library_page'),
          services: services,
        ),
      ),
    ),
  );
  await pumpFrames(tester);
}

Future<void> pumpBuildsPage(
  WidgetTester tester, {
  required Size size,
  BuildsMockController? controller,
}) async {
  await bindGoldenSurface(tester, size);
  await tester.pumpWidget(
    goldenApp(
      size: size,
      home: Scaffold(
        body: BuildsMockPage(
          key: const Key('builds_mock_page_host'),
          controller: controller ?? BuildsMockController(),
        ),
      ),
    ),
  );
  await pumpFrames(tester);
}

Future<void> pumpSettingsPage(
  WidgetTester tester, {
  required AppServices services,
  required Size size,
}) async {
  await bindGoldenSurface(tester, size);
  final armor = fakeDimArmor();
  final weapons = fakeDimWeapons();
  final matrix = fakeMatrixPath(services);
  addTearDown(armor.dispose);
  addTearDown(weapons.dispose);
  addTearDown(matrix.dispose);
  await tester.pumpWidget(
    goldenApp(
      size: size,
      home: Scaffold(
        body: SettingsPage(
          key: const Key('settings_page'),
          services: services,
          dimArmorImportController: armor,
          dimWeaponsImportController: weapons,
          warlockMatrixPathController: matrix,
          themeMode: ThemeMode.light,
          onThemeModeChanged: (_) {},
        ),
      ),
    ),
  );
  await pumpFrames(tester);
}

Future<void> pumpShellGolden(
  WidgetTester tester, {
  required AppServices services,
  required Size size,
  required int navIndex,
}) async {
  await bindGoldenSurface(tester, size);
  final armor = fakeDimArmor();
  final weapons = fakeDimWeapons();
  final matrix = fakeMatrixPath(services);
  addTearDown(armor.dispose);
  addTearDown(weapons.dispose);
  addTearDown(matrix.dispose);
  await tester.pumpWidget(
    goldenApp(
      size: size,
      home: Scaffold(
        body: Row(
          children: [
            NavigationRail(
              key: const Key('host_nav_rail'),
              selectedIndex: navIndex,
              onDestinationSelected: (_) {},
              labelType: NavigationRailLabelType.all,
              destinations: const [
                NavigationRailDestination(
                  icon: Icon(Icons.inventory_2_outlined),
                  selectedIcon: Icon(Icons.inventory_2),
                  label: Text('Catalog'),
                ),
                NavigationRailDestination(
                  icon: Icon(Icons.dashboard_customize_outlined),
                  selectedIcon: Icon(Icons.dashboard_customize),
                  label: Text('Sets'),
                ),
                NavigationRailDestination(
                  icon: Icon(Icons.construction_outlined),
                  selectedIcon: Icon(Icons.construction),
                  label: Text('Builds'),
                ),
                NavigationRailDestination(
                  icon: Icon(Icons.settings_outlined),
                  selectedIcon: Icon(Icons.settings),
                  label: Text('Settings'),
                ),
              ],
            ),
            const VerticalDivider(thickness: 1, width: 1),
            Expanded(
              child: IndexedStack(
                index: navIndex,
                children: [
                  CatalogPage(
                    key: const Key('catalog_page'),
                    services: services,
                  ),
                  SetsLibraryPage(
                    key: const Key('sets_library_page'),
                    services: services,
                  ),
                  BuildsMockPage(
                    key: const Key('builds_mock_page_host'),
                    controller: BuildsMockController(),
                  ),
                  SettingsPage(
                    key: const Key('settings_page'),
                    services: services,
                    dimArmorImportController: armor,
                    dimWeaponsImportController: weapons,
                    warlockMatrixPathController: matrix,
                    themeMode: ThemeMode.light,
                    onThemeModeChanged: (_) {},
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    ),
  );
  await pumpFrames(tester);
}
