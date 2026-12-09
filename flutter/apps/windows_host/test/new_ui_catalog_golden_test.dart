/// New-UI Catalog goldens (toggle ON). Synthetic fixture only.
@Tags(['ui_polish_golden'])
library;

import 'package:destiny2_manifest/destiny2_manifest.dart';
import 'package:destiny2_ui_flutter/destiny2_ui_flutter.dart';
import 'package:destiny2_windows_host/new_ui/catalog/new_ui_catalog_models.dart';
import 'package:destiny2_windows_host/new_ui/catalog/new_ui_catalog_page.dart';
import 'package:destiny2_windows_host/new_ui/shell/new_ui_shell.dart';
import 'package:destiny2_windows_host/new_ui/theme/new_ui_tokens.dart';
import 'package:destiny2_windows_host/theme/flap_theme.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

const _synthRows = <NewUiCatalogOwnedRow>[
  NewUiCatalogOwnedRow(
    hash: 1,
    itemName: 'Channeling Cowl (CODA)',
    slot: 'Helmet',
    setName: 'CODA',
    topStat: 'Health +24',
    ownedCount: 3,
  ),
  NewUiCatalogOwnedRow(
    hash: 2,
    itemName: 'Channeling Wraps (CODA)',
    slot: 'Gauntlets',
    setName: 'CODA',
    topStat: 'Grenade +17',
    ownedCount: 2,
  ),
  NewUiCatalogOwnedRow(
    hash: 3,
    itemName: 'Channeling Robes (CODA)',
    slot: 'Chest',
    setName: 'CODA',
    topStat: 'Class +24',
    ownedCount: 2,
  ),
  NewUiCatalogOwnedRow(
    hash: 4,
    itemName: 'Channeling Treads (CODA)',
    slot: 'Legs',
    setName: 'CODA',
    topStat: 'Health +17',
    ownedCount: 1,
  ),
  NewUiCatalogOwnedRow(
    hash: 5,
    itemName: 'Bond Judgment (CODA)',
    slot: 'Class item',
    setName: 'CODA',
    topStat: 'Grenade +24',
    ownedCount: 1,
  ),
  NewUiCatalogOwnedRow(
    hash: 6,
    itemName: 'Seventh Seraph Hood',
    slot: 'Helmet',
    setName: 'Seventh Seraph',
    topStat: 'Class +12',
    ownedCount: 1,
  ),
  NewUiCatalogOwnedRow(
    hash: 7,
    itemName: 'Seventh Seraph Gloves',
    slot: 'Gauntlets',
    setName: 'Seventh Seraph',
    topStat: 'Health +19',
    ownedCount: 1,
  ),
  NewUiCatalogOwnedRow(
    hash: 8,
    itemName: 'Seventh Seraph Robes',
    slot: 'Chest',
    setName: 'Seventh Seraph',
    topStat: 'Grenade +12',
    ownedCount: 2,
  ),
  NewUiCatalogOwnedRow(
    hash: 9,
    itemName: 'Seventh Seraph Boots',
    slot: 'Legs',
    setName: 'Seventh Seraph',
    topStat: 'Class +19',
    ownedCount: 2,
  ),
  NewUiCatalogOwnedRow(
    hash: 10,
    itemName: 'Seventh Seraph Bond',
    slot: 'Class item',
    setName: 'Seventh Seraph',
    topStat: 'Health +12',
    ownedCount: 1,
  ),
];

const _synthCollections = <NewUiCatalogCollectionRow>[
  NewUiCatalogCollectionRow(
    id: 'c1',
    name: 'CODA + Seventh Seraph kit',
    summary: 'Include: CODA, Seventh Seraph',
    matchCount: 10,
  ),
  NewUiCatalogCollectionRow(
    id: 'c2',
    name: 'Melee loop pieces',
    summary: 'Include: CODA, Dark Age',
    matchCount: 9,
  ),
  NewUiCatalogCollectionRow(
    id: 'c3',
    name: 'Exotic armor, Warlock',
    summary: 'Include: Exotic',
    matchCount: 5,
  ),
  NewUiCatalogCollectionRow(
    id: 'c4',
    name: "Everything except Legacy's Oath",
    summary: "Exclude: Legacy's Oath",
    matchCount: 21,
  ),
];

Future<void> _pumpCatalog(
  WidgetTester tester, {
  required Brightness brightness,
  bool collectionsEnabled = true,
  FacetFilter? initialFacet,
}) async {
  final binding = tester.binding;
  await binding.setSurfaceSize(const Size(1440, 900));
  binding.platformDispatcher.views.first.devicePixelRatio = 1.0;
  addTearDown(() async {
    await binding.setSurfaceSize(null);
  });

  final tokens =
      brightness == Brightness.dark ? NewUiTokens.dark : NewUiTokens.light;
  final base = buildFlapTheme(brightness: brightness);
  final flap = base.extension<FlapPalette>()!;
  final theme = ThemeData(
    useMaterial3: base.useMaterial3,
    brightness: brightness,
    colorScheme: base.colorScheme,
    scaffoldBackgroundColor: base.scaffoldBackgroundColor,
    appBarTheme: base.appBarTheme,
    textTheme: base.textTheme,
    primaryTextTheme: base.primaryTextTheme,
    splashFactory: NoSplash.splashFactory,
    extensions: <ThemeExtension<dynamic>>[flap, tokens],
  );

  final query = TextEditingController();
  addTearDown(query.dispose);

  await tester.pumpWidget(
    MaterialApp(
      debugShowCheckedModeBanner: false,
      theme: theme,
      darkTheme: theme,
      themeMode: brightness == Brightness.dark
          ? ThemeMode.dark
          : ThemeMode.light,
      home: Scaffold(
        body: NewUiShell(
          selectedIndex: 0,
          onDestinationSelected: (_) {},
          child: NewUiCatalogPage(
            rows: _synthRows,
            collections: _synthCollections,
            savedFilterCollectionsEnabled: collectionsEnabled,
            queryController: query,
            onQueryChanged: (_) {},
            activeCollectionId: 'c1',
          ),
        ),
      ),
    ),
  );
  await tester.pump();
  await tester.pump(const Duration(milliseconds: 50));

  // Seed include chips to match mockup (CODA + Seventh Seraph).
  if (initialFacet == null) {
    await tester.tap(find.byKey(const Key('new_ui_catalog_chip_CODA')));
    await tester.pump();
    await tester.tap(
      find.byKey(const Key('new_ui_catalog_chip_Seventh Seraph')),
    );
    await tester.pump();
  }
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  testWidgets('new_ui catalog dark golden', (tester) async {
    await _pumpCatalog(tester, brightness: Brightness.dark);
    expect(find.byKey(const Key('new_ui_catalog_page')), findsOneWidget);
    expect(find.byKey(const Key('new_ui_catalog_rail')), findsOneWidget);
    expect(find.byKey(const Key('new_ui_catalog_table')), findsOneWidget);
    expect(
      tester.widgetList(find.text('Channeling Cowl (CODA)')).length,
      greaterThanOrEqualTo(1),
    );
    await expectLater(
      find.byType(MaterialApp),
      matchesGoldenFile('goldens/new_ui/catalog_dark.png'),
    );
  });

  testWidgets('new_ui catalog light golden', (tester) async {
    await _pumpCatalog(tester, brightness: Brightness.light);
    expect(find.byKey(const Key('new_ui_catalog_page')), findsOneWidget);
    expect(find.byKey(const Key('new_ui_catalog_chips')), findsOneWidget);
    await expectLater(
      find.byType(MaterialApp),
      matchesGoldenFile('goldens/new_ui/catalog_light.png'),
    );
  });
}
