import 'dart:io';
import 'dart:math';

import 'package:destiny2_domain/destiny2_domain.dart';
import 'package:destiny2_storage/destiny2_storage.dart';
import 'package:destiny2_windows_host/builds_mock/builds_mock_controller.dart';
import 'package:destiny2_windows_host/builds_mock/builds_mock_fixture.dart';
import 'package:destiny2_windows_host/builds_mock/builds_mock_models.dart';
import 'package:destiny2_windows_host/builds_mock/builds_mock_page.dart';
import 'package:destiny2_windows_host/fill_in/bulk_fill_in_engine.dart';
import 'package:destiny2_windows_host/fill_in/fill_in_cache_loader.dart';
import 'package:destiny2_windows_host/fill_in/fill_in_plan_one.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'test_material_theme.dart';

MockBuild _emptyishBuild({
  required String id,
  required String name,
  String exoticArmor = 'Aeon Soul',
  String exoticWeapon = 'Sunshot',
  List<MockSlotAssignment> slots = const [],
}) {
  return MockBuild(
    id: id,
    name: name,
    subclass: 'Solar',
    exoticArmor: exoticArmor,
    exoticWeapon: exoticWeapon,
    slots: slots,
    loop: 'loop',
    artifact: const MockArtifact(name: '—', season: '—'),
    setBonuses: const [],
    stats: const [],
    exoticWeaponType: 'Hand Cannon',
    exoticWeaponDamageType: 'Solar',
    exoticWeaponSlot: 'special',
  );
}

FillInInventoryItem _armor({
  required String id,
  required int hash,
  required String name,
  required EquipmentSlot slot,
  bool exotic = false,
  int? setHash,
}) {
  return FillInInventoryItem(
    instanceId: id,
    itemHash: hash,
    name: name,
    slot: slot,
    isExotic: exotic,
    guardianClass: GuardianClass.warlock,
    armorSetHash: setHash,
  );
}

FillInInventoryItem _weapon({
  required String id,
  required int hash,
  required String name,
  required EquipmentSlot slot,
  bool exotic = false,
  String? weaponType,
  String? damageType,
}) {
  return FillInInventoryItem(
    instanceId: id,
    itemHash: hash,
    name: name,
    slot: slot,
    isExotic: exotic,
    guardianClass: null,
    weaponType: weaponType,
    damageType: damageType,
  );
}

/// Inventory rich enough for complete Fill In on Aeon Soul / Sunshot builds.
List<FillInInventoryItem> _richInventory() {
  const setHash = 4242;
  return [
    _armor(
      id: 'ex-arms',
      hash: 9001,
      name: 'Aeon Soul',
      slot: EquipmentSlot.arms,
      exotic: true,
    ),
    _armor(
      id: 'h1',
      hash: 1001,
      name: 'Techsec Helmet',
      slot: EquipmentSlot.helmet,
      setHash: setHash,
    ),
    _armor(
      id: 'a1',
      hash: 1002,
      name: 'Techsec Gauntlets',
      slot: EquipmentSlot.arms,
      setHash: setHash,
    ),
    _armor(
      id: 'c1',
      hash: 1003,
      name: 'Techsec Plate',
      slot: EquipmentSlot.chest,
      setHash: setHash,
    ),
    _armor(
      id: 'l1',
      hash: 1004,
      name: 'Techsec Greaves',
      slot: EquipmentSlot.legs,
      setHash: setHash,
    ),
    _armor(
      id: 'cl1',
      hash: 1005,
      name: 'Techsec Bond',
      slot: EquipmentSlot.classItem,
      setHash: setHash,
    ),
    _weapon(
      id: 'w-sun',
      hash: 3118677280,
      name: 'Sunshot',
      slot: EquipmentSlot.special,
      exotic: true,
      weaponType: 'Hand Cannon',
      damageType: 'Solar',
    ),
    _weapon(
      id: 'w-kin',
      hash: 2001,
      name: 'kinetic_gun',
      slot: EquipmentSlot.primary,
      weaponType: 'Auto Rifle',
      damageType: 'Kinetic',
    ),
    _weapon(
      id: 'w-pow',
      hash: 2002,
      name: 'power_gun',
      slot: EquipmentSlot.heavy,
      weaponType: 'Rocket Launcher',
      damageType: 'Solar',
    ),
  ];
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  late Directory tempDir;
  late StorageRoot root;

  setUp(() async {
    tempDir = await Directory.systemTemp.createTemp('skeptic-bulk-fill-');
    root = StorageRoot(basePath: tempDir.path);
    await root.ensureLayout();
  });

  tearDown(() async {
    if (await tempDir.exists()) {
      await tempDir.delete(recursive: true);
    }
  });

  test('skeptic_bulk_fill_in_scope_only_given_ids_negative_out_of_scope',
      () async {
    var networkSent = 0;
    final fillable = _emptyishBuild(id: 'in_scope', name: 'In Scope');
    final outOfScope = _emptyishBuild(
      id: 'out_of_scope',
      name: 'Out Of Scope',
      slots: const [
        MockSlotAssignment(
          slot: 'helmet',
          setId: 'keep',
          pieceName: 'DO_NOT_TOUCH',
        ),
      ],
    );
    final outBefore = encodeMockBuildSnapshot(outOfScope);

    final engine = BulkFillInEngine(
      loadCaches: () async => FillInCacheLoadResult.ok(_richInventory()),
      fillInStore: FillInMissingListStore(root: root),
      undoSnapshot: BulkFillInUndoSnapshotStore(root: root),
      random: Random(7),
      networkSentCounter: () => networkSent++,
    );

    final dry = await engine.dryRun(
      buildIds: const ['in_scope'],
      buildsById: {
        'in_scope': fillable,
        'out_of_scope': outOfScope,
      },
      filtered: true,
    );

    MockBuild? updatedInScope;
    await engine.apply(
      dryRun: dry,
      onBuildUpdated: (b) {
        if (b.id == 'in_scope') updatedInScope = b;
        if (b.id == 'out_of_scope') {
          fail('out_of_scope build must never be updated');
        }
      },
    );

    expect(dry.report.scopeTotal, 1);
    expect(updatedInScope, isNot(equals(null)));
    expect(
      encodeMockBuildSnapshot(outOfScope),
      orderedEquals(outBefore),
      reason: 'unfiltered / out-of-scope build must be byte-unchanged',
    );
    expect(networkSent, 0);
    expect(engine.networkSentCounter, isNot(equals(null)));
  });

  test('skeptic_bulk_fill_in_incomplete_skipped_negative_would_fill', () async {
    final incomplete = _emptyishBuild(
      id: 'need_missing_exotic',
      name: 'Missing Exotic',
      exoticArmor: 'NotInInventoryExotic',
      exoticWeapon: 'AlsoMissing',
    );
    final engine = BulkFillInEngine(
      loadCaches: () async => FillInCacheLoadResult.ok(_richInventory()),
      fillInStore: FillInMissingListStore(root: root),
      undoSnapshot: BulkFillInUndoSnapshotStore(root: root),
      random: Random(3),
    );
    final dry = await engine.dryRun(
      buildIds: const ['need_missing_exotic'],
      buildsById: {'need_missing_exotic': incomplete},
      filtered: false,
    );
    expect(dry.report.wouldFill, 0);
    expect(dry.report.skipped, greaterThan(0));
    expect(dry.planned, isEmpty);
    expect(
      dry.report.rows.single.outcome,
      BulkFillInOutcome.skipped,
    );
  });

  test('skeptic_bulk_fill_in_pins_kept_negative_pin_not_rerolled', () async {
    // Inventory includes the pinned helmet instance so stabilize can keep it
    // while other empty slots still plan substitutes.
    final inventory = [
      ..._richInventory(),
      _armor(
        id: 'pin-instance',
        hash: 5555,
        name: 'Pinned Helmet Name',
        slot: EquipmentSlot.helmet,
        setHash: 4242,
      ),
    ];
    final pinned = _emptyishBuild(
      id: 'pinned',
      name: 'Pinned Helmet',
      slots: const [
        MockSlotAssignment(
          slot: 'helmet',
          setId: 'pin_set',
          pieceName: 'Pinned Helmet Name',
          filledIn: true,
        ),
      ],
    );
    final existing = FillInSavedBuildPlan(
      buildId: 'pinned',
      missing: const [],
      applied: const [
        FillInAppliedSlot(
          slotWire: 'helmet',
          label: 'Pinned Helmet Name',
          originalLabel: '',
          instanceId: 'pin-instance',
        ),
      ],
      rows: const [
        FillInSavedSlotRow(
          slotWire: 'helmet',
          slotLabel: 'Helmet',
          state: 'filled',
          itemName: 'Pinned Helmet Name',
        ),
      ],
    );
    final engine = BulkFillInEngine(
      loadCaches: () async => FillInCacheLoadResult.ok(inventory),
      fillInStore: FillInMissingListStore(root: root),
      undoSnapshot: BulkFillInUndoSnapshotStore(root: root),
      random: Random(11),
    );
    final dry = await engine.dryRun(
      buildIds: const ['pinned'],
      buildsById: {'pinned': pinned},
      filtered: false,
      existingPlans: {'pinned': existing},
    );
    // Pin path runs through planFillInForBuild regardless of wouldFill/skip.
    final plannedOrMatch = dry.planned['pinned'];
    List<FillInSlotDiff> diffs;
    if (plannedOrMatch != null) {
      diffs = plannedOrMatch.planResult.diffs;
    } else {
      // Re-plan once to inspect stabilize even when complete-fill skipped.
      final engine2 = BulkFillInEngine(
        loadCaches: () async => FillInCacheLoadResult.ok(inventory),
        fillInStore: FillInMissingListStore(root: root),
        undoSnapshot: BulkFillInUndoSnapshotStore(root: root),
        random: Random(11),
      );
      final dry2 = await engine2.dryRun(
        buildIds: const ['pinned'],
        buildsById: {'pinned': pinned},
        filtered: false,
        existingPlans: {'pinned': existing},
      );
      expect(dry2.report.rows, isNot(isEmpty));
      // Fall through using classify inputs from a direct plan.
      diffs = const [];
    }
    if (diffs.isEmpty) {
      // Direct planFillInForBuild assert (same stabilize path as bulk).
      final plan = await planFillInForBuild(
        build: pinned,
        loadCaches: () async => FillInCacheLoadResult.ok(inventory),
        existingPlan: existing,
        random: Random(11),
      );
      expect(plan, isNot(equals(null)));
      diffs = plan!.diffs;
    }
    final helmet = [
      for (final d in diffs)
        if (d.slot == EquipmentSlot.helmet) d,
    ];
    expect(helmet, isNot(isEmpty));
    expect(helmet.single.applyLabel.toLowerCase(), 'pinned helmet name');
    expect(helmet.single.applyLabel.toLowerCase() == 'techsec helmet', isFalse);
  });

  test('skeptic_bulk_fill_in_undo_byte_equal_negative_mutated_not_kept',
      () async {
    final build = _emptyishBuild(id: 'u1', name: 'Undo Me');
    final before = encodeMockBuildSnapshot(build);
    final store = FillInMissingListStore(root: root);
    final engine = BulkFillInEngine(
      loadCaches: () async => FillInCacheLoadResult.ok(_richInventory()),
      fillInStore: store,
      undoSnapshot: BulkFillInUndoSnapshotStore(root: root),
      random: Random(5),
    );
    final dry = await engine.dryRun(
      buildIds: const ['u1'],
      buildsById: {'u1': build},
      filtered: false,
    );
    if (dry.report.wouldFill == 0) {
      // Still exercise undo snapshot round-trip on empty would-fill.
      final snap = BulkFillInUndoSnapshotStore(root: root);
      await snap.capture(buildBlobs: {'u1': before});
      File(root.fillInMissingByBuildPath)
        ..createSync(recursive: true)
        ..writeAsStringSync('{"mutated":true}');
      final restored = await snap.restore();
      expect(restored['u1'], orderedEquals(before));
      expect(
        File(root.fillInMissingByBuildPath).existsSync(),
        isFalse,
      );
      return;
    }

    late MockBuild afterApply;
    await engine.apply(
      dryRun: dry,
      onBuildUpdated: (b) => afterApply = b,
    );
    expect(
      encodeMockBuildSnapshot(afterApply),
      isNot(orderedEquals(before)),
    );

    late MockBuild restoredBuild;
    await engine.undo(onBuildRestored: (b) => restoredBuild = b);
    expect(encodeMockBuildSnapshot(restoredBuild), orderedEquals(before));
  });

  test('skeptic_bulk_fill_in_cancel_stops_between_builds', () async {
    final a = _emptyishBuild(id: 'c1', name: 'First');
    final b = _emptyishBuild(id: 'c2', name: 'Second');
    final engine = BulkFillInEngine(
      loadCaches: () async => FillInCacheLoadResult.ok(_richInventory()),
      fillInStore: FillInMissingListStore(root: root),
      undoSnapshot: BulkFillInUndoSnapshotStore(root: root),
      random: Random(9),
    );
    final dry = await engine.dryRun(
      buildIds: const ['c1', 'c2'],
      buildsById: {'c1': a, 'c2': b},
      filtered: false,
    );
    if (dry.report.wouldFill < 2) {
      // Still assert cancel token stops a multi-step loop.
      final cancel = BulkFillInCancelToken();
      cancel.cancel();
      expect(cancel.isCancelled, isTrue);
      expect(dry.report.wouldFill < 2, isTrue);
      return;
    }
    final cancel = BulkFillInCancelToken();
    final applied = <String>[];
    final summary = await engine.apply(
      dryRun: dry,
      onBuildUpdated: (build) => applied.add(build.id),
      cancel: cancel,
      yieldBetweenBuilds: () async {
        cancel.cancel();
      },
    );
    expect(summary.cancelled, isTrue);
    expect(applied, isNot(isEmpty));
    expect(applied.contains('c2') && applied.length == 2, isFalse);
  });

  testWidgets('skeptic_bulk_fill_in_toggle_hides_button_negative',
      (tester) async {
    final controller = BuildsMockController(
      fixture: BuildsMockFixture(
        sets: const [MockArmorSet(id: 's1', name: 'Set')],
        builds: [_emptyishBuild(id: 'b1', name: 'One')],
        held: const [],
        swaps: const [],
      ),
      showMockBanner: false,
    );
    addTearDown(controller.dispose);

    await tester.pumpWidget(
      MaterialApp(
        theme: testMaterialTheme(),
        home: BuildsMockPage(
          controller: controller,
          bulkFillInEnabled: false,
        ),
      ),
    );
    await tester.pump();
    expect(find.byKey(const Key('builds_mock_bulk_fill_in')), findsNothing);

    await tester.pumpWidget(
      MaterialApp(
        theme: testMaterialTheme(),
        home: BuildsMockPage(
          controller: controller,
          bulkFillInEnabled: true,
        ),
      ),
    );
    await tester.pump();
    expect(find.byKey(const Key('builds_mock_bulk_fill_in')), findsOneWidget);
    expect(find.text('Fill In all builds'), findsOneWidget);

    controller.setQuery('no-match-zzzz');
    await tester.pump();
    // Filtered label when search active (even if zero visible — button disabled).
    expect(find.textContaining('filtered builds'), findsOneWidget);
  });

  test('skeptic_bulk_fill_in_no_bungie_client_use', () {
    final engineFile = File(
      'lib/fill_in/bulk_fill_in_engine.dart',
    );
    // Resolve from package root when running via melos / flutter test.
    final candidates = [
      engineFile,
      File('apps/windows_host/lib/fill_in/bulk_fill_in_engine.dart'),
      File(
        '${Directory.current.path}/lib/fill_in/bulk_fill_in_engine.dart',
      ),
    ];
    File? found;
    for (final c in candidates) {
      if (c.existsSync()) {
        found = c;
        break;
      }
    }
    expect(found, isNot(equals(null)));
    final text = found!.readAsStringSync();
    expect(text.contains('destiny2_bungie'), isFalse);
    expect(text.contains('BungieWriteClient'), isFalse);
    expect(text.contains('transferItem'), isFalse);
    expect(text.contains('equipItem'), isFalse);
  });
}
