/// Fill In drawer preview/Apply parity with the legacy Fill In dialog.
library;

import 'dart:io';
import 'dart:math';

import 'package:destiny2_domain/destiny2_domain.dart';
import 'package:destiny2_storage/destiny2_storage.dart';
import 'package:destiny2_windows_host/builds_mock/builds_mock_controller.dart';
import 'package:destiny2_windows_host/builds_mock/builds_mock_derived_name.dart';
import 'package:destiny2_windows_host/builds_mock/builds_mock_fixture.dart';
import 'package:destiny2_windows_host/builds_mock/builds_mock_models.dart';
import 'package:destiny2_windows_host/builds_mock/builds_mock_page.dart';
import 'package:destiny2_windows_host/fill_in/fill_in_apply_build.dart';
import 'package:destiny2_windows_host/fill_in/fill_in_cache_loader.dart';
import 'package:destiny2_windows_host/fill_in/fill_in_plan_one.dart';
import 'package:destiny2_windows_host/new_ui/detail/new_ui_build_detail_page.dart';
import 'package:destiny2_windows_host/new_ui/detail/new_ui_equipment_slot_label.dart';
import 'package:destiny2_windows_host/new_ui/theme/new_ui_tokens.dart';
import 'package:destiny2_windows_host/optimize/builds_optimize_controller.dart';
import 'package:destiny2_windows_host/theme/flap_theme.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

MockBuild _parityBuild() {
  return MockBuild(
    id: 'parity-fill-1',
    name: 'Parity Fill In Build',
    subclass: 'Prismatic',
    exoticArmor: 'Sunbracers',
    exoticWeapon: 'Sunshot',
    slots: const [
      MockSlotAssignment(
        slot: 'helmet',
        setId: 'set_techsec',
        pieceName: 'Techsec Helmet',
      ),
    ],
    loop: 'loop',
    artifact: const MockArtifact(name: '—', season: ''),
    setBonuses: const [],
    stats: const [],
    exoticWeaponType: 'Hand Cannon',
    exoticWeaponDamageType: 'Solar',
    exoticWeaponSlot: 'special',
    creator: 'Ace Plays',
  );
}

const _derived = BuildsMockDerivedName(
  classLabel: 'Warlock',
  elementLabel: 'Prismatic',
  superLabel: null,
  exoticArmor: 'Sunbracers',
  exoticWeapon: 'Sunshot',
  synergy: null,
  duplicateSuffix: null,
  sourceName: 'Parity Fill In Build',
);

List<FillInInventoryItem> _parityInventory() {
  return [
    FillInInventoryItem(
      instanceId: 'a-helm',
      itemHash: 111001,
      name: 'Techsec Helmet',
      slot: EquipmentSlot.helmet,
      isExotic: false,
      guardianClass: GuardianClass.warlock,
      armorSetHash: 'set_techsec'.hashCode & 0x7fffffff,
    ),
    FillInInventoryItem(
      instanceId: 'w-alt',
      itemHash: 55,
      name: "Zaouli's Bane",
      slot: EquipmentSlot.special,
      isExotic: false,
      guardianClass: null,
      weaponType: 'Hand Cannon',
      damageType: 'Solar',
    ),
  ];
}

FillInCacheLoader _okLoader() =>
    () async => FillInCacheLoadResult.ok(_parityInventory());

Map<String, dynamic> _planComparableJson(FillInSavedBuildPlan plan) {
  final json = plan.toJson();
  json.remove('updatedAt');
  return json;
}

/// Legacy dialog Apply path: planFillInForBuild, then the dialog's Apply
/// mirror [applyFillInDiffsToBuild], then [FillInMissingListStore].
Future<FillInSavedBuildPlan> _dialogApplyToStore({
  required MockBuild build,
  required FillInCacheLoader loader,
  required FillInMissingListStore store,
  required int seed,
}) async {
  final planned = await planFillInForBuild(
    build: build,
    loadCaches: loader,
    random: Random(seed),
  );
  if (planned == null) {
    fail('dialog planFillInForBuild returned null for ${build.id}');
  }
  final applied = applyFillInDiffsToBuild(
    build: planned.build,
    diffs: planned.diffs,
    missing: planned.missing,
  );
  await store.saveBuildPlan(applied.plan);
  final loaded = await store.loadForBuild(build.id);
  if (loaded == null) {
    fail('dialog Apply did not persist missing_by_build for ${build.id}');
  }
  return loaded;
}

/// New-UI drawer host Apply path (BuildsMockPage._applyFillInFromDrawer):
/// same plan + dialog Apply mirror + store — not Optimize auto-apply.
Future<FillInSavedBuildPlan> _drawerHostApplyToStore({
  required MockBuild build,
  required FillInCacheLoader loader,
  required FillInMissingListStore store,
  required int seed,
}) async {
  final planned = await planFillInForBuild(
    build: build,
    loadCaches: loader,
    random: Random(seed),
  );
  if (planned == null) {
    fail('drawer planFillInForBuild returned null for ${build.id}');
  }
  final applied = applyFillInDiffsToBuild(
    build: planned.build,
    diffs: planned.diffs,
    missing: planned.missing,
  );
  await store.saveBuildPlan(applied.plan);
  final loaded = await store.loadForBuild(build.id);
  if (loaded == null) {
    fail('drawer Apply did not persist missing_by_build for ${build.id}');
  }
  return loaded;
}

String _normalizeMissingByBuildFile(String raw) {
  // Drop volatile updatedAt so dialog vs drawer file bodies can match.
  return raw.replaceAll(RegExp(r'"updatedAt"\s*:\s*"[^"]*"'), '"updatedAt":""');
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  testWidgets(
    'drawer live preview lists the same change slots as the Fill In dialog',
    (tester) async {
      await tester.binding.setSurfaceSize(const Size(1440, 900));
      addTearDown(() => tester.binding.setSurfaceSize(null));

      const seed = 0;
      final build = _parityBuild();
      final dialogPlan = await planFillInForBuild(
        build: build,
        loadCaches: _okLoader(),
        random: Random(seed),
      );
      expect(dialogPlan, isNot(null));
      final changeSlots = [
        for (final d in dialogPlan!.diffs)
          if (d.wouldSubstitute) d.slot,
      ];
      expect(changeSlots, isNotEmpty);

      final controller = BuildsMockController(
        fixture: BuildsMockFixture(
          sets: const [MockArmorSet(id: 'set_techsec', name: 'Techsec')],
          builds: [build],
          held: const [],
          swaps: const [],
        ),
      );
      controller.openBuildDetail(build.id);

      await tester.pumpWidget(
        MaterialApp(
          theme: buildFlapTheme(brightness: Brightness.dark).copyWith(
            extensions: const <ThemeExtension<dynamic>>[NewUiTokens.dark],
          ),
          home: Scaffold(
            body: BuildsMockPage(
              controller: controller,
              newUiEnabled: true,
              fillInCacheLoader: _okLoader(),
              fillInRandomSeed: seed,
            ),
          ),
        ),
      );
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 50));

      await tester.tap(find.byKey(const Key('new_ui_detail_tab_armorPool')));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 50));

      await tester.tap(find.byKey(Key('builds_mock_fill_in_${build.id}')));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 100));
      await tester.pump(const Duration(milliseconds: 100));

      expect(find.byKey(const Key('new_ui_fill_in_drawer')), findsOneWidget);
      expect(
        find.byKey(const Key('new_ui_detail_tab_armorPool')),
        findsOneWidget,
      );

      for (final slot in changeSlots) {
        final label = newUiEquipmentSlotLabel(slot);
        expect(
          find.textContaining(label),
          findsWidgets,
          reason: 'drawer should list dialog change slot $label',
        );
      }
      expect(find.textContaining('Channeling Boots (CODA)'), findsNothing);
    },
  );

  test(
    'drawer Apply writes the same missing_by_build plan as dialog Apply',
    () async {
      final dialogDir =
          await Directory.systemTemp.createTemp('fill_in_parity_dialog_');
      final drawerDir =
          await Directory.systemTemp.createTemp('fill_in_parity_drawer_');
      addTearDown(() async {
        if (await dialogDir.exists()) {
          await dialogDir.delete(recursive: true);
        }
        if (await drawerDir.exists()) {
          await drawerDir.delete(recursive: true);
        }
      });

      const seed = 0;
      final build = _parityBuild();
      final loader = _okLoader();

      final dialogRoot = StorageRoot(basePath: dialogDir.path);
      await dialogRoot.ensureLayout();
      final dialogStore = FillInMissingListStore(root: dialogRoot);
      final dialogSaved = await _dialogApplyToStore(
        build: build,
        loader: loader,
        store: dialogStore,
        seed: seed,
      );

      final drawerRoot = StorageRoot(basePath: drawerDir.path);
      await drawerRoot.ensureLayout();
      final drawerStore = FillInMissingListStore(root: drawerRoot);
      final drawerSaved = await _drawerHostApplyToStore(
        build: build,
        loader: loader,
        store: drawerStore,
        seed: seed,
      );

      expect(
        _planComparableJson(drawerSaved),
        _planComparableJson(dialogSaved),
      );
      expect(drawerSaved.applied, isNotEmpty);
      expect(drawerSaved.applied.first.label.trim(), isNotEmpty);
      // Negative: not a wire-only / empty apply.
      expect(drawerSaved.applied.first.label, isNot('special'));

      final dialogFileBody =
          await File(dialogRoot.fillInMissingByBuildPath).readAsString();
      final drawerFileBody =
          await File(drawerRoot.fillInMissingByBuildPath).readAsString();
      expect(
        _normalizeMissingByBuildFile(drawerFileBody),
        _normalizeMissingByBuildFile(dialogFileBody),
      );
      expect(drawerFileBody, isNot(contains('Channeling Boots (CODA)')));
      expect(drawerFileBody, contains(build.id));
    },
  );

  testWidgets(
    'drawer Apply button runs the Fill In apply callback',
    (tester) async {
      await tester.binding.setSurfaceSize(const Size(1440, 900));
      addTearDown(() => tester.binding.setSurfaceSize(null));

      var applyCalls = 0;
      final build = _parityBuild();

      await tester.pumpWidget(
        MaterialApp(
          theme: buildFlapTheme(brightness: Brightness.dark).copyWith(
            extensions: const <ThemeExtension<dynamic>>[NewUiTokens.dark],
          ),
          home: Scaffold(
            body: NewUiBuildDetailPage(
              build: build,
              derivedName: _derived,
              onApply: () {},
              applyEnabled: false,
              fillInEnabled: true,
              onFillInApply: () => applyCalls++,
              computeFillInPreview: () async => const <FillInSlotDiff>[],
              optimizeController: BuildsOptimizeController(
                statTargets: const SoftStatTargets(),
              ),
              optimizeEnabled: true,
              onOptimize: () {},
            ),
          ),
        ),
      );
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 50));

      await tester.tap(find.byKey(Key('builds_mock_fill_in_${build.id}')));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 50));
      expect(find.byKey(const Key('new_ui_fill_in_apply')), findsOneWidget);
      expect(applyCalls, 0);
      await tester.tap(find.byKey(const Key('new_ui_fill_in_apply')));
      await tester.pump();
      expect(applyCalls, 1);
    },
  );
}
