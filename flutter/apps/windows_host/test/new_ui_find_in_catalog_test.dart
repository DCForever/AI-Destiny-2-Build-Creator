/// Gap "Find in Catalog" seeds Catalog free-text (IndexedStack-alive page).
library;

import 'dart:io';

import 'package:destiny2_domain/destiny2_domain.dart';
import 'package:destiny2_windows_host/builds_mock/builds_mock_controller.dart';
import 'package:destiny2_windows_host/builds_mock/builds_mock_fixture.dart';
import 'package:destiny2_windows_host/builds_mock/builds_mock_models.dart';
import 'package:destiny2_windows_host/builds_mock/builds_mock_page.dart';
import 'package:destiny2_windows_host/catalog/catalog_page.dart';
import 'package:destiny2_windows_host/host_bootstrap.dart';
import 'package:destiny2_windows_host/new_ui/theme/new_ui_tokens.dart';
import 'package:destiny2_windows_host/theme/flap_theme.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'support/ui_polish_golden_harness.dart';

MockBuild _gapBuild() {
  return MockBuild(
    id: 'find-cat-1',
    name: 'Find Catalog Build',
    subclass: 'Prismatic',
    exoticArmor: 'Dawn Chorus',
    exoticWeapon: 'Ergo Sum',
    slots: const [
      MockSlotAssignment(
        slot: 'helmet',
        setId: 'set_a',
        pieceName: 'Dawn Chorus',
        isExoticSlot: true,
      ),
    ],
    loop: 'loop',
    artifact: const MockArtifact(name: '—', season: ''),
    setBonuses: const [
      MockSetBonus(
        setId: 'set_b',
        setName: 'Seventh Seraph',
        pieces: 1,
        tier: '2pc',
        text: "Rasputin's Wrath",
      ),
    ],
    stats: const [],
    creator: 'Ace Plays',
  );
}

BuildGapReport _gapReport() {
  return const BuildGapReport(
    ideal: BuildGapIdealRequirements(
      lockedExoticName: 'Dawn Chorus',
      setBonusGoals: [
        SetBonusCoverageGoal(setBonusKey: 'Seventh Seraph', minPieces: 2),
      ],
      statTargets: {},
    ),
    gaps: [
      BuildGap(
        kind: BuildGapKind.missingSetPieces,
        setBonusKey: 'Seventh Seraph',
        minPieces: 2,
        ownedSlots: [EquipmentSlot.legs],
        missingSlots: [EquipmentSlot.classItem],
        summary: 'need 1 more Seventh Seraph',
      ),
    ],
  );
}

class _CatalogSeedHarness extends StatefulWidget {
  const _CatalogSeedHarness({
    required this.services,
    required this.controller,
    required this.gapReports,
  });

  final AppServices services;
  final BuildsMockController controller;
  final Map<String, BuildGapReport> gapReports;

  @override
  State<_CatalogSeedHarness> createState() => _CatalogSeedHarnessState();
}

class _CatalogSeedHarnessState extends State<_CatalogSeedHarness> {
  /// Start on Builds so Catalog is already mounted in the IndexedStack.
  int _index = 1;
  String? _seedQuery;
  int _seedToken = 0;

  void _openCatalogWithSet(String setBonusKey) {
    final q = setBonusKey.trim();
    setState(() {
      _seedQuery = q.isEmpty ? null : q;
      _seedToken++;
      _index = 0;
    });
  }

  void _openCatalogPlain() {
    setState(() {
      _seedQuery = null;
      _seedToken++;
      _index = 0;
    });
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: Column(
        children: [
          TextButton(
            key: const Key('harness_open_catalog_plain'),
            onPressed: _openCatalogPlain,
            child: const Text('Catalog nav'),
          ),
          Expanded(
            child: IndexedStack(
              index: _index,
              children: [
                CatalogPage(
                  key: const Key('catalog_page'),
                  services: widget.services,
                  seedQuery: _seedQuery,
                  seedQueryToken: _seedToken,
                ),
                BuildsMockPage(
                  key: const Key('builds_mock_page_host'),
                  controller: widget.controller,
                  newUiEnabled: true,
                  gapReportsByBuildId: widget.gapReports,
                  onOpenCatalog: _openCatalogWithSet,
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  late Directory tempDir;
  late AppServices services;

  setUp(() async {
    tempDir = await Directory.systemTemp.createTemp('find_in_catalog_');
    services = await openOfflineServices(tempDir);
  });

  tearDown(() async {
    await services.dispose();
    if (await tempDir.exists()) {
      await tempDir.delete(recursive: true);
    }
  });

  testWidgets(
    'Find in Catalog puts the set name in Catalog search on an alive page',
    (tester) async {
      await tester.binding.setSurfaceSize(const Size(1440, 900));
      addTearDown(() => tester.binding.setSurfaceSize(null));

      final controller = BuildsMockController(
        fixture: BuildsMockFixture(
          sets: const [MockArmorSet(id: 'set_b', name: 'Seventh Seraph')],
          builds: [_gapBuild()],
          held: const [],
          swaps: const [],
        ),
      );
      controller.openBuildDetail('find-cat-1');

      await tester.pumpWidget(
        MaterialApp(
          theme: buildFlapTheme(brightness: Brightness.dark).copyWith(
            extensions: const <ThemeExtension<dynamic>>[NewUiTokens.dark],
          ),
          home: _CatalogSeedHarness(
            services: services,
            controller: controller,
            gapReports: {'find-cat-1': _gapReport()},
          ),
        ),
      );
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 50));

      // Catalog already exists offstage (IndexedStack); query starts empty.
      expect(
        find.byKey(const Key('catalog_page'), skipOffstage: false),
        findsOneWidget,
      );

      await tester.tap(find.byKey(const Key('new_ui_detail_tab_gapReport')));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 50));

      expect(
        find.byKey(const Key('new_ui_gap_find_catalog_Seventh Seraph')),
        findsOneWidget,
      );
      await tester.tap(
        find.byKey(const Key('new_ui_gap_find_catalog_Seventh Seraph')),
      );
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 50));

      final queryField = tester.widget<TextField>(
        find.byKey(const Key('catalog_query')),
      );
      expect(queryField.controller?.text, 'Seventh Seraph');
      // Negative: name was not dropped / replaced with a different set.
      expect(queryField.controller?.text, isNot('CODA'));
      expect(queryField.controller?.text, isNotEmpty);

      // Normal Catalog visit clears the sticky gap query.
      await tester.tap(find.byKey(const Key('harness_open_catalog_plain')));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 50));
      final cleared = tester.widget<TextField>(
        find.byKey(const Key('catalog_query')),
      );
      expect(cleared.controller?.text, isEmpty);
    },
  );
}
