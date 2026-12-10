/// Header Optimize must open Armor pool results (not a silent Overview no-op).
library;

import 'dart:io';
import 'dart:ui' as ui;

import 'package:destiny2_domain/destiny2_domain.dart';
import 'package:destiny2_windows_host/builds_mock/builds_mock_derived_name.dart';
import 'package:destiny2_windows_host/builds_mock/builds_mock_models.dart';
import 'package:destiny2_windows_host/new_ui/detail/new_ui_build_detail_page.dart';
import 'package:destiny2_windows_host/new_ui/theme/new_ui_tokens.dart';
import 'package:destiny2_windows_host/optimize/builds_optimize_apply.dart';
import 'package:destiny2_windows_host/optimize/builds_optimize_controller.dart';
import 'package:destiny2_windows_host/theme/flap_theme.dart';
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:google_fonts/google_fonts.dart';

const _derived = BuildsMockDerivedName(
  classLabel: 'Warlock',
  elementLabel: 'Solar',
  superLabel: 'Well of Radiance',
  exoticArmor: 'Dawn Chorus',
  exoticWeapon: 'Ergo Sum',
  synergy: 'Soft Touch',
  duplicateSuffix: null,
  sourceName: 'Synthetic Optimize Header',
);

MockBuild _synthBuild() {
  return const MockBuild(
    id: 'opt-header-01',
    name: 'Synthetic Optimize Header',
    subclass: 'Prismatic',
    exoticArmor: 'Dawn Chorus',
    exoticWeapon: 'Ergo Sum',
    slots: [
      MockSlotAssignment(
        slot: 'helmet',
        setId: 'set_a',
        pieceName: 'Dawn Chorus',
        isExoticSlot: true,
        statTotal: 68,
      ),
    ],
    loop: 'Grenade recharge via Soft Touch.',
    artifact: MockArtifact(name: '—', season: ''),
    setBonuses: [
      MockSetBonus(
        setId: 'set_a',
        setName: 'CODA',
        pieces: 2,
        tier: '2pc',
        text: '2pc CODA',
      ),
    ],
    stats: [
      MockStatTotal(id: MockStatId.weapons, value: 90),
    ],
    creator: 'Ace Plays',
    // Synthetic share URL only — never a real DIM loadout.
    dimLink: 'https://dim.gg/synthetic-optimize-header',
  );
}

List<FillInInventoryItem> _synthArmorCsv() {
  return [
    for (var i = 0; i < EquipmentSlot.armorSlots.length; i++)
      FillInInventoryItem(
        instanceId: 'synth-armor-$i',
        itemHash: 50100 + i,
        slot: EquipmentSlot.armorSlots[i],
        isExotic: i == 0,
        guardianClass: GuardianClass.warlock,
        name: 'CODA ${EquipmentSlot.armorSlots[i].wireName}',
        location: 'vault',
        statValues: const {
          ArmorStatName.health: 20,
          ArmorStatName.melee: 25,
          ArmorStatName.weapons: 15,
        },
      ),
  ];
}

Future<ArmorOptimizeResponse> _fakeOptimize(
  ArmorOptimizeRequest request,
) async {
  return ArmorOptimizeResponse(
    combinations: [
      ArmorCombination(
        pieces: [
          for (final slot in EquipmentSlot.armorSlots)
            ArmorOptimizePiece(
              slot: slot,
              itemHash: 7000 + slot.index,
              instanceId: 'opt-${slot.wireName}',
              itemName: 'CODA ${slot.wireName}',
              isExotic: false,
              setBonusKey: 'CODA',
            ),
        ],
        estimatedStats: const {
          ArmorStatName.health: 70,
          ArmorStatName.melee: 100,
          ArmorStatName.grenade: 50,
          ArmorStatName.superStat: 40,
          ArmorStatName.classStat: 60,
          ArmorStatName.weapons: 90,
        },
        incompleteEstimate: false,
        setBonusSummary: const [
          SetBonusSummaryEntry(
            setBonusKey: 'CODA',
            pieceCount: 4,
            active2pc: true,
            active4pc: true,
          ),
        ],
        reusePieceCount: 0,
        score: 400,
        meetsSoftThresholds: true,
      ),
    ],
    truncated: false,
    evaluatedCount: 1,
  );
}

Future<void> _pumpDetail(
  WidgetTester tester, {
  required BuildsOptimizeController optimize,
  required VoidCallback onOptimize,
  bool optimizeEnabled = true,
}) async {
  GoogleFonts.config.allowRuntimeFetching = false;
  await tester.binding.setSurfaceSize(const Size(1440, 900));
  addTearDown(() => tester.binding.setSurfaceSize(null));

  await tester.pumpWidget(
    MaterialApp(
      debugShowCheckedModeBanner: false,
      theme: buildFlapTheme(brightness: Brightness.dark).copyWith(
        extensions: const <ThemeExtension<dynamic>>[NewUiTokens.dark],
      ),
      home: Scaffold(
        body: RepaintBoundary(
          key: const Key('optimize_header_shot_root'),
          child: NewUiBuildDetailPage(
            build: _synthBuild(),
            derivedName: _derived,
            onApply: () {},
            applyEnabled: false,
            onOptimize: onOptimize,
            optimizeEnabled: optimizeEnabled,
            optimizeController: optimize,
            initialTab: NewUiDetailTab.overview,
          ),
        ),
      ),
    ),
  );
  await tester.pump();
}

Directory? _shotDir;

Future<void> _savePng(WidgetTester tester, String name) async {
  await tester.pump();
  await tester.pump(const Duration(milliseconds: 50));
  final boundary = tester.renderObject<RenderRepaintBoundary>(
    find.byKey(const Key('optimize_header_shot_root')),
  );
  await tester.runAsync(() async {
    final image = await boundary.toImage(pixelRatio: 1.0);
    final bytes = await image.toByteData(format: ui.ImageByteFormat.png);
    expect(bytes!.lengthInBytes, greaterThan(2048));
    // Skeptic path guard: never hardcode agent artifact dirs in tests.
    _shotDir ??= Directory.systemTemp.createTempSync('optimize_header_shots_');
    File('${_shotDir!.path}/$name.png')
        .writeAsBytesSync(bytes.buffer.asUint8List());
  });
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  testWidgets(
    'header Optimize with DIM armor CSV opens Armor pool results',
    (tester) async {
      final optimize = BuildsOptimizeController(
        loadArmorItems: () async => _synthArmorCsv(),
        optimizeRunner: _fakeOptimize,
        setBonusKeyByItemHash: {
          for (var i = 0; i < 8; i++) 50100 + i: 'CODA',
        },
        knownSetKeys: const {'CODA'},
      );
      await optimize.refreshArmorCsv();
      expect(optimize.armorItems, isNotEmpty);

      var optimizeCalls = 0;
      Future<void>? pendingOptimize;
      await _pumpDetail(
        tester,
        optimize: optimize,
        onOptimize: () {
          optimizeCalls++;
          pendingOptimize = optimize.runOptimize(
            build: _synthBuild(),
            mode: BuildsOptimizeMode.panel,
          );
        },
      );

      expect(find.byKey(const Key('new_ui_detail_overview')), findsOneWidget);
      expect(find.byKey(const Key('new_ui_detail_armor_pool')), findsNothing);

      // Before: Overview still visible — capture the no-op baseline frame.
      await _savePng(tester, 'before_optimize_header_overview');

      await tester.tap(find.byKey(const Key('builds_mock_optimize_opt-header-01')));
      await tester.pump();
      expect(pendingOptimize, isA<Future<void>>());
      await pendingOptimize!;
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 50));

      expect(optimizeCalls, 1);
      expect(
        tester.widgetList(find.byKey(const Key('new_ui_detail_armor_pool'))).length,
        1,
      );
      expect(find.byKey(const Key('new_ui_optimize_results')), findsOneWidget);
      expect(optimize.combinations, isNotEmpty);
      expect(find.textContaining('combination'), findsOneWidget);
      // Panel mode only — build copy unchanged until Use this result.
      expect(optimize.panelOpen, isTrue);
      expect(optimize.appliedResultIndex, isNull);

      await _savePng(tester, 'after_optimize_header_with_csv');
    },
  );

  testWidgets(
    'header Optimize with no DIM armor CSV shows clear missing message',
    (tester) async {
      final optimize = BuildsOptimizeController(
        loadArmorItems: () async => null,
      );
      await optimize.refreshArmorCsv();
      expect(optimize.armorItems, isEmpty);

      Future<void>? pendingOptimize;
      await _pumpDetail(
        tester,
        optimize: optimize,
        optimizeEnabled: true,
        onOptimize: () {
          pendingOptimize = optimize.runOptimize(
            build: _synthBuild(),
            mode: BuildsOptimizeMode.panel,
          );
        },
      );

      await tester.tap(find.byKey(const Key('builds_mock_optimize_opt-header-01')));
      await tester.pump();
      await pendingOptimize!;
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 50));

      expect(find.byKey(const Key('new_ui_detail_armor_pool')), findsOneWidget);
      expect(find.byKey(const Key('new_ui_optimize_missing_csv')), findsOneWidget);
      expect(
        find.byKey(const Key('new_ui_optimize_missing_message')),
        findsOneWidget,
      );
      expect(find.textContaining(kBuildsOptimizeNoCsvReason), findsWidgets);
      expect(optimize.combinations, isEmpty);
      expect(optimize.error, kBuildsOptimizeNoCsvReason);
      expect(optimize.armorAppliedBuild, isNull);

      await _savePng(tester, 'after_optimize_header_missing_csv');
    },
  );

  test(
    'Optimize panel path constants document no Bungie write / equip',
    () {
      // Caption + mode enum are the contract: panel waits for confirm and
      // never equips Bungie inventory from Optimize itself.
      expect(
        kBuildsMockDetailUndoCaption,
        contains('never Mario files or Bungie inventory'),
      );
      expect(BuildsOptimizeMode.panel.name, 'panel');
      expect(BuildsOptimizeMode.autoApplyFirst.name, 'autoApplyFirst');
      expect(
        kBuildsOptimizeNoCsvReason,
        startsWith('Import a DIM Armor CSV'),
      );
    },
  );
}
