import 'package:destiny2_domain/destiny2_domain.dart';
import 'package:destiny2_windows_host/builds_mock/builds_mock_derived_name.dart';
import 'package:destiny2_windows_host/builds_mock/builds_mock_models.dart';
import 'package:destiny2_windows_host/new_ui/detail/new_ui_build_detail_page.dart';
import 'package:destiny2_windows_host/new_ui/detail/subclass_plug_presentation.dart';
import 'package:destiny2_windows_host/new_ui/theme/new_ui_tokens.dart';
import 'package:destiny2_windows_host/optimize/builds_optimize_controller.dart';
import 'package:destiny2_windows_host/theme/flap_theme.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

const _derived = BuildsMockDerivedName(
  classLabel: 'Warlock',
  elementLabel: 'Prismatic',
  superLabel: null,
  exoticArmor: 'Dawn Chorus',
  exoticWeapon: 'Ergo Sum',
  synergy: null,
  duplicateSuffix: null,
  sourceName: 'Synthetic layout',
);

MockBuild _build() {
  return const MockBuild(
    id: 'tabs-layout-a',
    name: 'Synthetic layout',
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
    loop: 'Synthetic loop',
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
      MockStatTotal(id: MockStatId.health, value: 70),
      MockStatTotal(id: MockStatId.weapons, value: 90),
    ],
    creator: 'Ace Plays',
  );
}

void _expectOne(Key key) {
  expect(find.byKey(key), findsOneWidget);
}

void _expectNoFlutterException(WidgetTester tester) {
  expect(tester.takeException(), isNull);
}

Future<void> _pumpDetail(
  WidgetTester tester, {
  BuildsOptimizeController? optimizeController,
  bool fillInEnabled = true,
  Size size = const Size(1440, 900),
  Future<List<FillInSlotDiff>?> Function()? computeFillInPreview,
}) async {
  await tester.binding.setSurfaceSize(size);
  addTearDown(() => tester.binding.setSurfaceSize(null));

  var fillInTapped = false;
  await tester.pumpWidget(
    MaterialApp(
      theme: buildFlapTheme(brightness: Brightness.dark).copyWith(
        extensions: const <ThemeExtension<dynamic>>[NewUiTokens.dark],
      ),
      home: Scaffold(
        body: NewUiBuildDetailPage(
          build: _build(),
          derivedName: _derived,
          onApply: () {},
          applyEnabled: false,
          fillInEnabled: fillInEnabled,
          onFillInApply: () => fillInTapped = true,
          computeFillInPreview: computeFillInPreview,
          optimizeController: optimizeController,
          subclassAbilities: subclassPlugsFromNames(const ['Nova Bomb']),
          subclassAspects: subclassPlugsFromNames(const ['Bleed']),
          subclassFragments:
              subclassPlugsFromNames(const ['Echo of Underworld']),
          artifactPerks: const ['Anti-Barrier Pulse'],
        ),
      ),
    ),
  );
  await tester.pump();
  await tester.pump(const Duration(milliseconds: 50));
  expect(fillInTapped, isFalse);
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  testWidgets('dedicated tab bodies mount; build key survives tab hops',
      (tester) async {
    await _pumpDetail(tester, optimizeController: BuildsOptimizeController());

    expect(find.byKey(const Key('new_ui_detail_tabs')), findsOneWidget);
    expect(
      find.byKey(const Key('new_ui_build_detail_tabs-layout-a')),
      findsOneWidget,
    );
    expect(find.byKey(const Key('new_ui_detail_overview')), findsOneWidget);

    await tester.tap(find.byKey(const Key('new_ui_detail_tab_subclass')));
    await tester.pump();
    expect(find.byKey(const Key('new_ui_detail_subclass')), findsOneWidget);
    expect(find.text('SUBCLASS · PRISMATIC'), findsOneWidget);

    await tester.tap(find.byKey(const Key('new_ui_detail_tab_weapons')));
    await tester.pump();
    expect(find.byKey(const Key('new_ui_detail_weapons_tab')), findsOneWidget);
    expect(find.byKey(const Key('new_ui_weapons_current')), findsOneWidget);

    await tester.tap(find.byKey(const Key('new_ui_detail_tab_armorPool')));
    await tester.pump();
    expect(find.byKey(const Key('new_ui_detail_armor_pool')), findsOneWidget);
    expect(find.byKey(const Key('new_ui_optimize_results')), findsOneWidget);

    await tester.tap(find.byKey(const Key('new_ui_detail_tab_gapReport')));
    await tester.pump();
    expect(find.byKey(const Key('new_ui_detail_gap_empty')), findsOneWidget);

    await tester.tap(find.byKey(const Key('new_ui_detail_tab_overview')));
    await tester.pump();
    expect(
      find.byKey(const Key('new_ui_build_detail_tabs-layout-a')),
      findsOneWidget,
    );
  });

  testWidgets('Fill In opens drawer; armor pool tab stays visible beside it',
      (tester) async {
    await _pumpDetail(
      tester,
      optimizeController: BuildsOptimizeController(),
    );

    await tester.tap(find.byKey(const Key('new_ui_detail_tab_armorPool')));
    await tester.pump();
    expect(
      find.byKey(const Key('builds_mock_fill_in_tabs-layout-a')),
      findsOneWidget,
    );

    await tester.tap(
      find.byKey(const Key('builds_mock_fill_in_tabs-layout-a')),
    );
    await tester.pump();
    expect(find.byKey(const Key('new_ui_fill_in_apply')), findsOneWidget);
    expect(find.text('Fill In · dry run'), findsOneWidget);

    await tester.tap(find.byKey(const Key('new_ui_fill_in_apply')));
    await tester.pump();
    expect(find.byKey(const Key('new_ui_fill_in_drawer')), findsNothing);
  });

  testWidgets('armor pool tab shows empty state without optimize controller',
      (tester) async {
    await _pumpDetail(tester, optimizeController: null);
    await tester.tap(find.byKey(const Key('new_ui_detail_tab_armorPool')));
    await tester.pump();
    expect(find.byKey(const Key('new_ui_detail_armor_pool_empty')),
        findsOneWidget);
    expect(find.byKey(const Key('new_ui_detail_armor_pool')), findsNothing);
  });

  testWidgets('Fill In preview failures remain contained in the drawer',
      (tester) async {
    await _pumpDetail(
      tester,
      computeFillInPreview: () async => throw StateError('preview failed'),
    );

    await tester.tap(
      find.byKey(const Key('builds_mock_fill_in_tabs-layout-a')),
    );
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 50));

    _expectOne(const Key('new_ui_fill_in_drawer'));
    _expectNoFlutterException(tester);
  });

  testWidgets('narrow detail scrolls tabs and clamps Fill In drawer',
      (tester) async {
    await _pumpDetail(tester, size: const Size(420, 900));

    expect(find.byKey(const Key('new_ui_detail_tabs')), findsOneWidget);
    await tester.tap(
      find.byKey(const Key('builds_mock_fill_in_tabs-layout-a')),
    );
    await tester.pump();

    _expectOne(const Key('new_ui_fill_in_drawer'));
    expect(
      tester.getSize(find.byKey(const Key('new_ui_fill_in_drawer'))).width,
      lessThanOrEqualTo(396),
    );
    _expectNoFlutterException(tester);
  });
}
