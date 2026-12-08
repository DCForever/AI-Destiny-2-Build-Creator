/// New-UI build detail tab goldens (Subclass, Weapons, Armor pool, Gap, Fill In).
@Tags(['ui_polish_golden'])
library;

import 'package:destiny2_domain/destiny2_domain.dart';
import 'package:destiny2_ui_flutter/destiny2_ui_flutter.dart';
import 'package:destiny2_windows_host/builds_mock/builds_mock_derived_name.dart';
import 'package:destiny2_windows_host/builds_mock/builds_mock_models.dart';
import 'package:destiny2_windows_host/new_ui/detail/new_ui_build_detail_page.dart';
import 'package:destiny2_windows_host/new_ui/detail/new_ui_set_bonus_descriptions.dart';
import 'package:destiny2_windows_host/new_ui/theme/new_ui_tokens.dart';
import 'package:destiny2_windows_host/optimize/builds_optimize_controller.dart';
import 'package:destiny2_windows_host/theme/flap_theme.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:google_fonts/google_fonts.dart';

const _kCoda2PcDescription =
    'Final blows with Light weapons grants stacks of Light Polarity, which '
    'grants Grenade stat. Final blows with Darkness or Kinetic weapons grants '
    'stacks of Dark Polarity, which grants stacks of Melee stat.';
const _kSeventhSeraph2PcDescription =
    'Final blows with area-of-effect damage, Solar abilities, Seventh Seraph '
    'weapons, or IKELOS weapons grant Warmind Charges. Each stack of Warmind '
    'Charge increases your Weapons and Grenade stats.';

const _derived = BuildsMockDerivedName(
  classLabel: 'Warlock',
  elementLabel: 'Prismatic',
  superLabel: null,
  exoticArmor: 'Dawn Chorus',
  exoticWeapon: 'Ergo Sum',
  synergy: null,
  duplicateSuffix: null,
  sourceName: 'Highest Damage Ergo Sum Warlock Build',
);

MockBuild _detailSynth() {
  return MockBuild(
    id: 'detail-tabs-g1',
    name: 'Highest Damage Ergo Sum Warlock Build',
    subclass: 'Prismatic',
    exoticArmor: 'Dawn Chorus',
    exoticWeapon: 'Ergo Sum',
    slots: const [
      MockSlotAssignment(
        slot: 'primary',
        setId: 'w_kinetic',
        pieceName: '',
      ),
      MockSlotAssignment(
        slot: 'special',
        setId: 'w_energy',
        pieceName: '',
      ),
      MockSlotAssignment(
        slot: 'heavy',
        setId: 'exotic_weapon',
        pieceName: 'Ergo Sum',
        isExoticSlot: true,
        filledIn: true,
      ),
      MockSlotAssignment(
        slot: 'helmet',
        setId: 'set_a',
        pieceName: 'Dawn Chorus',
        isExoticSlot: true,
        statTotal: 68,
      ),
      MockSlotAssignment(
        slot: 'arms',
        setId: 'set_a',
        pieceName: 'Channeling Wraps (CODA)',
        statTotal: 64,
      ),
      MockSlotAssignment(
        slot: 'chest',
        setId: 'set_a',
        pieceName: 'Channeling Robes (CODA)',
        statTotal: 66,
      ),
      MockSlotAssignment(
        slot: 'legs',
        setId: 'set_b',
        pieceName: 'Seventh Seraph Boots',
        statTotal: 62,
      ),
      MockSlotAssignment(
        slot: 'class_item',
        setId: 'set_b',
        pieceName: 'Seventh Seraph Bond',
        statTotal: 60,
      ),
    ],
    loop:
        'Slide to get amplified, deal damage, and the set keeps printing orbs '
        'for restoration and radiant.',
    does: 'High single-target Ergo Sum damage with orb generation.',
    armorSetProposal: '2pc CODA + 2pc Seventh Seraph',
    artifact: const MockArtifact(name: '—', season: ''),
    setBonuses: const [
      MockSetBonus(
        setId: 'set_a',
        setName: 'CODA',
        pieces: 2,
        tier: '2pc',
        text: 'Between Poles · CODA',
      ),
      MockSetBonus(
        setId: 'set_b',
        setName: 'Seventh Seraph',
        pieces: 2,
        tier: '2pc',
        text: 'Rasputin\'s Wrath · Seventh Seraph',
      ),
    ],
    stats: const [
      MockStatTotal(id: MockStatId.health, value: 70),
      MockStatTotal(id: MockStatId.melee, value: 30),
      MockStatTotal(id: MockStatId.grenade, value: 100),
      MockStatTotal(id: MockStatId.superAbility, value: 40),
      MockStatTotal(id: MockStatId.classAbility, value: 60),
      MockStatTotal(id: MockStatId.weapons, value: 90),
    ],
    creator: 'Ace Plays',
  );
}

BuildGapReport _synthGapReport() {
  return const BuildGapReport(
    ideal: BuildGapIdealRequirements(
      lockedExoticItemHash: 900001,
      lockedExoticName: 'Dawn Chorus',
      setBonusGoals: [
        SetBonusCoverageGoal(setBonusKey: 'CODA', minPieces: 4),
        SetBonusCoverageGoal(setBonusKey: 'Seventh Seraph', minPieces: 4),
      ],
      statTargets: {ArmorStatName.weapons: 100},
    ),
    gaps: [
      BuildGap(
        kind: BuildGapKind.missingSetPieces,
        setBonusKey: 'CODA',
        minPieces: 4,
        ownedSlots: [EquipmentSlot.arms, EquipmentSlot.chest],
        missingSlots: [EquipmentSlot.legs, EquipmentSlot.classItem],
        summary:
            'need 2 more CODA pieces; have arms+chest, missing legs+class item',
      ),
      BuildGap(
        kind: BuildGapKind.missingSetPieces,
        setBonusKey: 'Seventh Seraph',
        minPieces: 4,
        ownedSlots: [EquipmentSlot.legs, EquipmentSlot.classItem],
        missingSlots: [
          EquipmentSlot.helmet,
          EquipmentSlot.arms,
          EquipmentSlot.chest,
        ],
        summary:
            'need 2 more Seventh Seraph pieces; have legs+bond, missing '
            'helmet+arms+chest',
      ),
      BuildGap(
        kind: BuildGapKind.statShortfall,
        stat: ArmorStatName.weapons,
        targetValue: 100,
        bestReachable: 90,
        summary: 'Weapons target 100, best reachable 90',
      ),
    ],
    bestOwned: BuildGapBestOwned(
      estimatedStats: {ArmorStatName.weapons: 90},
      statShortfalls: {ArmorStatName.weapons: 10},
      note: 'Best owned kit from synthetic DIM armor pool.',
      combination: ArmorCombination(
        pieces: [
          ArmorOptimizePiece(
            slot: EquipmentSlot.helmet,
            itemHash: 91001,
            instanceId: 'tabs-golden-h',
            itemName: 'Dawn Chorus',
            isExotic: true,
          ),
          ArmorOptimizePiece(
            slot: EquipmentSlot.arms,
            itemHash: 91002,
            instanceId: 'tabs-golden-a',
            itemName: 'Channeling Wraps (CODA)',
            isExotic: false,
            setBonusKey: 'CODA',
          ),
          ArmorOptimizePiece(
            slot: EquipmentSlot.chest,
            itemHash: 91003,
            instanceId: 'tabs-golden-c',
            itemName: 'Channeling Robes (CODA)',
            isExotic: false,
            setBonusKey: 'CODA',
          ),
          ArmorOptimizePiece(
            slot: EquipmentSlot.legs,
            itemHash: 91004,
            instanceId: 'tabs-golden-l',
            itemName: 'Seventh Seraph Boots',
            isExotic: false,
            setBonusKey: 'Seventh Seraph',
          ),
          ArmorOptimizePiece(
            slot: EquipmentSlot.classItem,
            itemHash: 91005,
            instanceId: 'tabs-golden-ci',
            itemName: 'Seventh Seraph Bond',
            isExotic: false,
            setBonusKey: 'Seventh Seraph',
          ),
        ],
        estimatedStats: {ArmorStatName.weapons: 90},
        incompleteEstimate: false,
        setBonusSummary: [],
        reusePieceCount: 0,
        score: 90,
        meetsSoftThresholds: false,
      ),
    ),
  );
}

Future<void> _pumpDetail(
  WidgetTester tester, {
  required Brightness brightness,
  NewUiDetailTab initialTab = NewUiDetailTab.overview,
  BuildGapReport? gapReport,
  bool fillInEnabled = true,
  VoidCallback? onFillInApply,
}) async {
  GoogleFonts.config.allowRuntimeFetching = false;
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

  final optimize = BuildsOptimizeController(
    statTargets: const SoftStatTargets({ArmorStatName.weapons: 100}),
  );

  await tester.pumpWidget(
    MaterialApp(
      debugShowCheckedModeBanner: false,
      theme: theme,
      darkTheme: theme,
      themeMode:
          brightness == Brightness.dark ? ThemeMode.dark : ThemeMode.light,
      home: Scaffold(
        body: NewUiBuildDetailPage(
          build: _detailSynth(),
          derivedName: _derived,
          onApply: () {},
          applyEnabled: false,
          fillInEnabled: fillInEnabled,
          onFillInApply: onFillInApply ?? () {},
          optimizeController: optimize,
          initialTab: initialTab,
          gapReport: gapReport,
          statTargets: const {MockStatId.weapons: 100},
          setBonusDescriptionsBySetAndPieces: {
            setBonusDescriptionKey('CODA', 2): _kCoda2PcDescription,
            setBonusDescriptionKey('Seventh Seraph', 2):
                _kSeventhSeraph2PcDescription,
          },
          subclassAbilities: const [
            'Grenade',
            'Melee',
            'Class ability',
            'Super',
          ],
          subclassAspects: const ['Starcrossed', 'Feed the Void'],
          subclassFragments: const [
            'Echo of Vestige',
            'Facet of Courage',
            'Facet of Grace',
          ],
          artifactPerks: const [
            'Anti-Barrier Hand Cannon',
            'Elemental Siphon',
          ],
          armorMods: const ['Ashes to Assets', 'Grenade Kickstart'],
        ),
      ),
    ),
  );
  await tester.pump();
  await tester.pump(const Duration(milliseconds: 50));
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  testWidgets('new_ui detail subclass tab dark golden', (tester) async {
    await _pumpDetail(
      tester,
      brightness: Brightness.dark,
      initialTab: NewUiDetailTab.subclass,
    );
    expect(find.byKey(const Key('new_ui_detail_subclass')), findsOneWidget);
    expect(find.text('SUBCLASS · PRISMATIC'), findsOneWidget);
    expect(find.text('Starcrossed'), findsOneWidget);
    expect(find.text('Echo of Vestige'), findsOneWidget);
    expect(find.byKey(const Key('new_ui_subclass_synergy')), findsOneWidget);
    await expectLater(
      find.byType(MaterialApp),
      matchesGoldenFile('goldens/new_ui/detail_subclass_dark.png'),
    );
  });

  testWidgets('new_ui detail subclass tab light golden', (tester) async {
    await _pumpDetail(
      tester,
      brightness: Brightness.light,
      initialTab: NewUiDetailTab.subclass,
    );
    expect(find.text('Feed the Void'), findsOneWidget);
    expect(find.text('Facet of Courage'), findsOneWidget);
    expect(find.byKey(const Key('new_ui_subclass_aspects')), findsOneWidget);
    await expectLater(
      find.byType(MaterialApp),
      matchesGoldenFile('goldens/new_ui/detail_subclass_light.png'),
    );
  });

  testWidgets('new_ui detail weapons tab dark golden', (tester) async {
    await _pumpDetail(
      tester,
      brightness: Brightness.dark,
      initialTab: NewUiDetailTab.weapons,
    );
    expect(find.byKey(const Key('new_ui_detail_weapons_tab')), findsOneWidget);
    expect(find.byKey(const Key('new_ui_weapons_current')), findsOneWidget);
    expect(find.text('Ergo Sum'), findsWidgets);
    expect(find.textContaining('Empty in the link'), findsWidgets);
    expect(find.byKey(const Key('new_ui_weapons_synergy')), findsOneWidget);
    await expectLater(
      find.byType(MaterialApp),
      matchesGoldenFile('goldens/new_ui/detail_weapons_dark.png'),
    );
  });

  testWidgets('new_ui detail weapons tab light golden', (tester) async {
    await _pumpDetail(
      tester,
      brightness: Brightness.light,
      initialTab: NewUiDetailTab.weapons,
    );
    expect(find.text('CURRENT WEAPONS'), findsOneWidget);
    expect(find.byKey(const Key('new_ui_weapons_recommended')), findsOneWidget);
    expect(
      find.byKey(const Key('new_ui_weapons_current_power')),
      findsOneWidget,
    );
    await expectLater(
      find.byType(MaterialApp),
      matchesGoldenFile('goldens/new_ui/detail_weapons_light.png'),
    );
  });

  testWidgets('new_ui detail armor pool tab dark golden', (tester) async {
    await _pumpDetail(
      tester,
      brightness: Brightness.dark,
      initialTab: NewUiDetailTab.armorPool,
    );
    expect(find.byKey(const Key('new_ui_detail_armor_pool')), findsOneWidget);
    expect(find.byKey(const Key('new_ui_optimize_results')), findsOneWidget);
    expect(
      find.text('No optimize results yet. Run Optimize from the header.'),
      findsOneWidget,
    );
    expect(find.text('OPTIMIZE'), findsOneWidget);
    await expectLater(
      find.byType(MaterialApp),
      matchesGoldenFile('goldens/new_ui/detail_armor_pool_dark.png'),
    );
  });

  testWidgets('new_ui detail armor pool tab light golden', (tester) async {
    await _pumpDetail(
      tester,
      brightness: Brightness.light,
      initialTab: NewUiDetailTab.armorPool,
    );
    expect(
      find.textContaining('DIM Armor CSV'),
      findsWidgets,
    );
    expect(find.byKey(const Key('new_ui_detail_tab_armorPool')), findsOneWidget);
    await expectLater(
      find.byType(MaterialApp),
      matchesGoldenFile('goldens/new_ui/detail_armor_pool_light.png'),
    );
  });

  testWidgets('new_ui detail gap report tab dark golden', (tester) async {
    await _pumpDetail(
      tester,
      brightness: Brightness.dark,
      initialTab: NewUiDetailTab.gapReport,
      gapReport: _synthGapReport(),
    );
    expect(find.byKey(const Key('new_ui_detail_gap')), findsOneWidget);
    expect(find.byKey(const Key('new_ui_gap_ideal')), findsOneWidget);
    expect(find.text('Weapons target 100, best reachable 90'), findsOneWidget);
    expect(find.text('Exotic · Dawn Chorus'), findsOneWidget);
    await expectLater(
      find.byType(MaterialApp),
      matchesGoldenFile('goldens/new_ui/detail_gap_dark.png'),
    );
  });

  testWidgets('new_ui detail gap report tab light golden', (tester) async {
    await _pumpDetail(
      tester,
      brightness: Brightness.light,
      initialTab: NewUiDetailTab.gapReport,
      gapReport: _synthGapReport(),
    );
    final report = _synthGapReport();
    expect(report.hasGaps, isTrue);
    expect(find.text('4pc CODA'), findsOneWidget);
    expect(find.textContaining('3 gaps'), findsOneWidget);
    await expectLater(
      find.byType(MaterialApp),
      matchesGoldenFile('goldens/new_ui/detail_gap_light.png'),
    );
  });

  testWidgets('new_ui detail fill-in drawer dark golden', (tester) async {
    await _pumpDetail(
      tester,
      brightness: Brightness.dark,
      initialTab: NewUiDetailTab.armorPool,
    );
    await tester.tap(
      find.byKey(const Key('builds_mock_fill_in_detail-tabs-g1')),
    );
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 50));
    expect(find.byKey(const Key('new_ui_fill_in_drawer')), findsOneWidget);
    expect(find.text('Fill In · dry run'), findsOneWidget);
    expect(find.byKey(const Key('new_ui_detail_armor_pool')), findsOneWidget);
    expect(
      find.textContaining('arms: Channeling Wraps (CODA)'),
      findsOneWidget,
    );
    await expectLater(
      find.byType(MaterialApp),
      matchesGoldenFile('goldens/new_ui/detail_fill_in_drawer_dark.png'),
    );
  });
}