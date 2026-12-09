import 'dart:io';

import 'package:destiny2_domain/destiny2_domain.dart';
import 'package:destiny2_windows_host/builds_mock/builds_gap_report_section.dart';
import 'package:destiny2_windows_host/builds_mock/builds_mock_controller.dart';
import 'package:destiny2_windows_host/builds_mock/builds_mock_models.dart';
import 'package:destiny2_windows_host/builds_mock/builds_mock_page.dart';
import 'package:destiny2_windows_host/theme/flap_theme.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

/// Fixture gap report — synthetic names/hashes only (no real inventory).
BuildGapReport fixtureGapReport() {
  return const BuildGapReport(
    ideal: BuildGapIdealRequirements(
      lockedExoticItemHash: 777,
      lockedExoticName: 'Ophidian Aspect',
      setBonusGoals: [
        SetBonusCoverageGoal(setBonusKey: 'Techsec', minPieces: 4),
      ],
      statTargets: {ArmorStatName.weapons: 100},
    ),
    gaps: [
      BuildGap(
        kind: BuildGapKind.missingExotic,
        exoticItemHash: 777,
        exoticName: 'Ophidian Aspect',
        summary:
            'missing exotic Ophidian Aspect — not in inventory, may be '
            'pullable from Collections',
      ),
      BuildGap(
        kind: BuildGapKind.missingSetPieces,
        setBonusKey: 'Techsec',
        minPieces: 4,
        ownedSlots: [EquipmentSlot.helmet, EquipmentSlot.arms],
        missingSlots: [
          EquipmentSlot.chest,
          EquipmentSlot.legs,
          EquipmentSlot.classItem,
        ],
        summary:
            'need 2 more Techsec pieces; have helmet+arms, missing '
            'chest+legs+class item',
      ),
      BuildGap(
        kind: BuildGapKind.statShortfall,
        stat: ArmorStatName.weapons,
        targetValue: 100,
        bestReachable: 80,
        summary: 'Weapons target 100, best reachable 80',
      ),
    ],
    bestOwned: BuildGapBestOwned(
      estimatedStats: {ArmorStatName.weapons: 80},
      statShortfalls: {ArmorStatName.weapons: 20},
      note: 'Best loadout from owned inventory (fixture).',
      combination: ArmorCombination(
        pieces: [
          ArmorOptimizePiece(
            slot: EquipmentSlot.helmet,
            itemHash: 1,
            instanceId: 'fixture-h',
            itemName: 'Techsec Helm',
            isExotic: false,
            setBonusKey: 'Techsec',
          ),
          ArmorOptimizePiece(
            slot: EquipmentSlot.arms,
            itemHash: 2,
            instanceId: 'fixture-a',
            itemName: 'Techsec Grasps',
            isExotic: false,
            setBonusKey: 'Techsec',
          ),
          ArmorOptimizePiece(
            slot: EquipmentSlot.chest,
            itemHash: 3,
            instanceId: 'fixture-c',
            itemName: 'Other Plate',
            isExotic: false,
          ),
          ArmorOptimizePiece(
            slot: EquipmentSlot.legs,
            itemHash: 4,
            instanceId: 'fixture-l',
            itemName: 'Other Greaves',
            isExotic: false,
          ),
          ArmorOptimizePiece(
            slot: EquipmentSlot.classItem,
            itemHash: 5,
            instanceId: 'fixture-ci',
            itemName: 'Other Bond',
            isExotic: false,
          ),
        ],
        estimatedStats: {ArmorStatName.weapons: 80},
        incompleteEstimate: false,
        setBonusSummary: [],
        reusePieceCount: 0,
        score: 80,
        meetsSoftThresholds: false,
      ),
    ),
  );
}

MockBuild _build(String id) {
  return MockBuild(
    id: id,
    name: 'Gap fixture build',
    subclass: 'Strand',
    exoticArmor: 'Ophidian Aspect',
    exoticWeapon: '',
    slots: const [],
    loop: 'loop',
    artifact: const MockArtifact(name: '—', season: '—'),
    setBonuses: const [],
    stats: const [],
  );
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  testWidgets('gap report section shows summaries when gaps exist',
      (tester) async {
    final report = fixtureGapReport();
    await tester.binding.setSurfaceSize(const Size(720, 640));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    tester.view.devicePixelRatio = 1.0;
    addTearDown(() => tester.view.resetDevicePixelRatio());

    await tester.pumpWidget(
      MaterialApp(
        theme: buildFlapTheme(brightness: Brightness.light),
        home: Scaffold(
          body: SingleChildScrollView(
            child: BuildsGapReportSection(report: report),
          ),
        ),
      ),
    );
    await tester.pump();

    expect(find.byType(BuildsGapReportSection), findsOneWidget);
    expect(find.byKey(const Key('builds_gap_report_title')), findsOneWidget);
    expect(
      find.textContaining('missing exotic Ophidian Aspect'),
      findsOneWidget,
    );
    expect(find.textContaining('need 2 more Techsec pieces'), findsOneWidget);
    expect(
      find.textContaining('Weapons target 100, best reachable 80'),
      findsOneWidget,
    );
    expect(find.byKey(const Key('builds_gap_report_best')), findsOneWidget);
    // Negative: empty-gap report must not render the section card.
    await tester.pumpWidget(
      MaterialApp(
        theme: buildFlapTheme(brightness: Brightness.light),
        home: const Scaffold(
          body: BuildsGapReportSection(
            report: BuildGapReport(
              ideal: BuildGapIdealRequirements(),
            ),
          ),
        ),
      ),
    );
    await tester.pump();
    expect(find.byKey(const Key('builds_gap_report_section')), findsNothing);
    expect(find.byKey(const Key('builds_gap_report_title')), findsNothing);
  });

  testWidgets('build detail injects fixture gap report section', (tester) async {
    final controller = BuildsMockController(
      fixture: BuildsMockFixture(
        sets: const [],
        builds: [_build('gap_build')],
        held: const [],
        swaps: const [],
      ),
    );
    await tester.binding.setSurfaceSize(const Size(1440, 1200));
    addTearDown(() => tester.binding.setSurfaceSize(null));

    await tester.pumpWidget(
      MaterialApp(
        theme: buildFlapTheme(brightness: Brightness.light),
        home: Scaffold(
          body: BuildsMockPage(
            controller: controller,
            gapReportsByBuildId: {'gap_build': fixtureGapReport()},
          ),
        ),
      ),
    );
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 50));
    await tester.tap(find.byKey(const Key('builds_mock_card_gap_build')).first);
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 50));

    expect(find.byKey(const Key('builds_mock_build_detail')), findsOneWidget);
    expect(
      find.textContaining('Ideal set would need: exotic Ophidian Aspect'),
      findsOneWidget,
    );
    expect(
      find.textContaining('may be pullable from Collections'),
      findsOneWidget,
    );
    // Negative: without inject, detail has no gap section.
    await tester.pumpWidget(
      MaterialApp(
        theme: buildFlapTheme(brightness: Brightness.light),
        home: Scaffold(
          body: BuildsMockPage(controller: controller),
        ),
      ),
    );
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 50));
    await tester.tap(find.byKey(const Key('builds_mock_card_gap_build')).first);
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 50));
    expect(
      find.textContaining('may be pullable from Collections'),
      findsNothing,
    );
  });

  testWidgets('golden_gap_report_section_ahem_fixed_dpr', (tester) async {
    // Goldens: Ahem (default test font), fixed DPR/size; assert real on Linux.
    await tester.binding.setSurfaceSize(const Size(640, 520));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    tester.view.devicePixelRatio = 1.0;
    addTearDown(() => tester.view.resetDevicePixelRatio());

    await tester.pumpWidget(
      MaterialApp(
        theme: buildFlapTheme(brightness: Brightness.light),
        home: Scaffold(
          body: Center(
            child: SizedBox(
              width: 600,
              child: BuildsGapReportSection(report: fixtureGapReport()),
            ),
          ),
        ),
      ),
    );
    await tester.pump();

    await expectLater(
      find.byKey(const Key('builds_gap_report_section')),
      matchesGoldenFile('goldens/builds_gap_report_section.png'),
    );

    if (!kIsWeb && Platform.isLinux) {
      final golden = File(
        'test/goldens/builds_gap_report_section.png',
      );
      // Relative to package root when run via `flutter test` from windows_host.
      final local = File.fromUri(
        Directory.current.uri.resolve(
          'test/goldens/builds_gap_report_section.png',
        ),
      );
      expect(
        local.existsSync(),
        isTrue,
        reason: 'Linux golden at package-resolved path after matchesGoldenFile',
      );
      expect(
        golden.existsSync(),
        isTrue,
        reason: 'Linux golden at test/goldens relative path after matchesGoldenFile',
      );
    }
  });
}
