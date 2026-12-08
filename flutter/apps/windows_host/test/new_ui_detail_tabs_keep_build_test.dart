import 'package:destiny2_windows_host/builds_mock/builds_mock_controller.dart';
import 'package:destiny2_windows_host/builds_mock/builds_mock_fixture.dart';
import 'package:destiny2_windows_host/builds_mock/builds_mock_models.dart';
import 'package:destiny2_windows_host/builds_mock/builds_mock_page.dart';
import 'package:destiny2_windows_host/new_ui/theme/new_ui_tokens.dart';
import 'package:destiny2_windows_host/theme/flap_theme.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

MockBuild _build(String id) {
  return MockBuild(
    id: id,
    name: 'Synthetic $id',
    subclass: 'Prismatic',
    exoticArmor: 'Dawn Chorus',
    exoticWeapon: 'Ergo Sum',
    slots: const [
      MockSlotAssignment(
        slot: 'helmet',
        setId: 'set_a',
        pieceName: 'Dawn Chorus',
        isExoticSlot: true,
        statTotal: 68,
      ),
    ],
    loop: 'Synthetic loop',
    artifact: const MockArtifact(name: '—', season: ''),
    setBonuses: const [
      MockSetBonus(
        setId: 'set_a',
        setName: 'CODA',
        pieces: 2,
        tier: '2pc',
        text: '2pc CODA',
      ),
    ],
    stats: const [
      MockStatTotal(id: MockStatId.health, value: 70),
      MockStatTotal(id: MockStatId.melee, value: 55),
      MockStatTotal(id: MockStatId.grenade, value: 100),
      MockStatTotal(id: MockStatId.superAbility, value: 90),
      MockStatTotal(id: MockStatId.classAbility, value: 60),
      MockStatTotal(id: MockStatId.weapons, value: 90),
    ],
    creator: 'Ace Plays',
  );
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  testWidgets('tab switching keeps the selected build', (tester) async {
    await tester.binding.setSurfaceSize(const Size(1440, 900));
    addTearDown(() => tester.binding.setSurfaceSize(null));

    final controller = BuildsMockController(
      fixture: BuildsMockFixture(
        sets: const [MockArmorSet(id: 'set_a', name: 'CODA')],
        builds: [
          _build('keep-a'),
          _build('keep-b'),
        ],
        held: const [],
        swaps: const [],
      ),
    );
    controller.openBuildDetail('keep-a');

    await tester.pumpWidget(
      MaterialApp(
        theme: buildFlapTheme(brightness: Brightness.dark).copyWith(
          extensions: const <ThemeExtension<dynamic>>[NewUiTokens.dark],
        ),
        home: Scaffold(
          body: BuildsMockPage(
            controller: controller,
            newUiEnabled: true,
          ),
        ),
      ),
    );
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 50));

    expect(find.byKey(const Key('new_ui_build_detail_keep-a')), findsOneWidget);
    expect(controller.selectedId, 'keep-a');

    await tester.tap(find.byKey(const Key('new_ui_detail_tab_subclass')));
    await tester.pump();
    expect(find.byKey(const Key('new_ui_build_detail_keep-a')), findsOneWidget);
    expect(controller.selectedId, 'keep-a');
    expect(controller.showingBuildDetail, isTrue);

    await tester.tap(find.byKey(const Key('new_ui_detail_tab_weapons')));
    await tester.pump();
    expect(find.byKey(const Key('new_ui_build_detail_keep-a')), findsOneWidget);
    expect(controller.selectedId, 'keep-a');

    await tester.tap(find.byKey(const Key('new_ui_detail_tab_overview')));
    await tester.pump();
    expect(find.byKey(const Key('new_ui_detail_overview')), findsOneWidget);
    expect(controller.selectedId, 'keep-a');
  });
}
