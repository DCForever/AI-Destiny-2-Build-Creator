/// BUG-20261210-002: Weapons tab "+ Add to build" enables after select and
/// writes the chosen weapon into the build draft only.
library;

import 'dart:io';
import 'dart:ui' as ui;

import 'package:destiny2_windows_host/builds_mock/builds_mock_controller.dart';
import 'package:destiny2_windows_host/builds_mock/builds_mock_fixture.dart';
import 'package:destiny2_windows_host/builds_mock/builds_mock_models.dart';
import 'package:destiny2_windows_host/new_ui/detail/new_ui_weapon_draft.dart';
import 'package:destiny2_windows_host/new_ui/detail/new_ui_weapons_tab.dart';
import 'package:destiny2_windows_host/new_ui/theme/new_ui_tokens.dart';
import 'package:destiny2_windows_host/theme/flap_theme.dart';
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:google_fonts/google_fonts.dart';

const _recs = <NewUiWeaponRecommendation>[
  NewUiWeaponRecommendation(
    slot: 'Kinetic',
    name: 'Seventh Seraph Carbine',
    subtype: 'Kinetic Auto Rifle',
    why: 'Synthetic synergy reason',
    inventoryLabel: 'Owned',
    canAdd: true,
  ),
  NewUiWeaponRecommendation(
    slot: 'Energy',
    name: 'Seventh Seraph CQC-12',
    subtype: 'Solar Shotgun',
    why: 'Synthetic energy reason',
    inventoryLabel: 'Owned',
    canAdd: true,
  ),
];

MockBuild _emptyKineticBuild() {
  return const MockBuild(
    id: 'weapon-add-01',
    name: 'Synthetic Weapons Add',
    subclass: 'Prismatic',
    exoticArmor: 'Dawn Chorus',
    exoticWeapon: 'Ergo Sum',
    slots: [
      MockSlotAssignment(
        slot: 'heavy',
        setId: 'exotic_weapon',
        pieceName: 'Ergo Sum',
        isExoticSlot: true,
      ),
    ],
    loop: 'Synthetic loop',
    artifact: MockArtifact(name: '—', season: ''),
    setBonuses: [],
    stats: [],
    creator: 'Synth',
    dimLink: 'https://dim.gg/synthetic-weapons-add',
  );
}

Directory? _shotDir;

Future<void> _capture(WidgetTester tester, String name) async {
  await tester.pump();
  await tester.pump(const Duration(milliseconds: 50));
  final boundary = tester.renderObject<RenderRepaintBoundary>(
    find.byKey(const Key('weapons_add_shot_boundary')),
  );
  await tester.runAsync(() async {
    final image = await boundary.toImage(pixelRatio: 1.0);
    final bytes = await image.toByteData(format: ui.ImageByteFormat.png);
    expect(bytes!.lengthInBytes, greaterThan(1024));
    _shotDir ??= Directory.systemTemp.createTempSync('weapons_add_shots_');
    File('${_shotDir!.path}/$name.png')
        .writeAsBytesSync(bytes.buffer.asUint8List());
  });
}

ThemeData _theme() {
  GoogleFonts.config.allowRuntimeFetching = false;
  return buildFlapTheme(brightness: Brightness.dark).copyWith(
    splashFactory: NoSplash.splashFactory,
    extensions: const <ThemeExtension<dynamic>>[NewUiTokens.dark],
  );
}

Future<void> _pumpTab(
  WidgetTester tester, {
  required List<NewUiWeaponRecommendation> recs,
  required void Function(NewUiWeaponRecommendation) onAdd,
  MockBuild? build,
}) async {
  await tester.binding.setSurfaceSize(const Size(1100, 720));
  addTearDown(() => tester.binding.setSurfaceSize(null));
  await tester.pumpWidget(
    MaterialApp(
      theme: _theme(),
      home: Scaffold(
        body: RepaintBoundary(
          key: const Key('weapons_add_shot_boundary'),
          child: NewUiWeaponsTab(
            loadout: build ?? _emptyKineticBuild(),
            rankBySynergy: true,
            onSynergyChanged: (_) {},
            synergyRecommendations: recs,
            onAddToBuild: onAdd,
          ),
        ),
      ),
    ),
  );
  await tester.pump();
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  testWidgets(
    'weapons add disabled until select; then draft gets weapon',
    (tester) async {
      final controller = BuildsMockController(
        fixture: BuildsMockFixture(
          sets: const [MockArmorSet(id: 's1', name: 'Set')],
          builds: [_emptyKineticBuild()],
          held: const [],
          swaps: const [],
        ),
        showMockBanner: false,
      );
      addTearDown(controller.dispose);
      controller.openBuildDetail('weapon-add-01');

      await _pumpTab(
        tester,
        recs: _recs,
        onAdd: (rec) {
          final live = controller.selected!;
          final updated =
              applyWeaponRecommendationToDraft(build: live, rec: rec);
          if (updated != null) controller.replaceBuild(updated);
        },
      );

      // Before select: Add control is present but disabled.
      expect(
        find.byKey(const Key('new_ui_weapons_add_to_build_disabled')),
        findsWidgets,
      );
      expect(
        find.byKey(const Key('new_ui_weapons_add_to_build')),
        findsNothing,
      );
      await _capture(tester, 'before_add_disabled');

      await tester.tap(find.byKey(const Key('new_ui_weapons_rec_0')));
      await tester.pump();

      final enabled = find.byKey(const Key('new_ui_weapons_add_to_build'));
      expect(enabled.evaluate().length, equals(1));
      await _capture(tester, 'after_select_enabled');

      await tester.tap(enabled);
      await tester.pump();

      final primary = controller.selected!.slots
          .where((s) => s.slot == 'primary')
          .single;
      expect(primary.pieceName, equals('Seventh Seraph Carbine'));
      expect(primary.filledIn, isTrue);
      expect(
        controller.selected!.slots
            .where((s) => s.slot == 'heavy')
            .single
            .pieceName,
        equals('Ergo Sum'),
      );
    },
  );

  test('applyWeaponRecommendationToDraft refuses named pin overwrite', () {
    final build = _emptyKineticBuild().copyWith(
      slots: const [
        MockSlotAssignment(
          slot: 'primary',
          setId: 'weapon',
          pieceName: 'Already There',
        ),
        MockSlotAssignment(
          slot: 'heavy',
          setId: 'exotic_weapon',
          pieceName: 'Ergo Sum',
          isExoticSlot: true,
        ),
      ],
    );
    final updated = applyWeaponRecommendationToDraft(
      build: build,
      rec: _recs.first,
    );
    expect(updated, isNull);
  });
}
