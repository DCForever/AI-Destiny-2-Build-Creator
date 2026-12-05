import 'dart:convert';
import 'dart:io';
import 'dart:math';
import 'dart:typed_data';

import 'package:destiny2_domain/destiny2_domain.dart';
import 'package:destiny2_storage/destiny2_storage.dart';
import 'package:destiny2_windows_host/builds_mock/builds_mock_controller.dart';
import 'package:destiny2_windows_host/builds_mock/builds_mock_fixture.dart';
import 'package:destiny2_windows_host/builds_mock/builds_mock_models.dart';
import 'package:destiny2_windows_host/builds_mock/builds_mock_page.dart';
import 'package:destiny2_windows_host/builds_mock/bulk_fill_in_dialog.dart';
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

/// Throws on the Nth [saveBuildPlan] (1-based). Uses real disk (unit tests).
class _ThrowOnSaveNStore extends FillInMissingListStore {
  _ThrowOnSaveNStore({
    required super.root,
    required this.throwOnSaveN,
  });

  final int throwOnSaveN;
  var saveCount = 0;

  @override
  Future<void> saveBuildPlan(FillInSavedBuildPlan plan) async {
    saveCount++;
    if (saveCount == throwOnSaveN) {
      throw StateError('injected saveBuildPlan failure on #$throwOnSaveN');
    }
    return super.saveBuildPlan(plan);
  }
}

/// In-memory Fill In store for widget tests (no dart:io under fake-async).
class _MemoryFillInStore extends FillInMissingListStore {
  _MemoryFillInStore({required super.root, this.throwOnSaveN});

  final int? throwOnSaveN;
  var saveCount = 0;
  final _plans = <String, FillInSavedBuildPlan>{};

  @override
  Future<FillInSavedBuildPlan?> loadForBuild(String buildId) async {
    return _plans[buildId];
  }

  @override
  Future<void> clearBuild(String buildId) async {
    _plans.remove(buildId);
  }

  @override
  Future<void> saveBuildPlan(FillInSavedBuildPlan plan) async {
    saveCount++;
    if (throwOnSaveN != null && saveCount == throwOnSaveN) {
      throw StateError('injected saveBuildPlan failure on #$throwOnSaveN');
    }
    _plans[plan.buildId] = plan;
  }
}

/// Throws on capture; does NOT override [hasSnapshot] (N1 coverage).
class _ThrowOnCaptureStore extends BulkFillInUndoSnapshotStore {
  _ThrowOnCaptureStore({required super.root});

  @override
  Future<void> capture({
    required Map<String, Uint8List> buildBlobs,
    required Map<String, Uint8List?> priorPlanBlobs,
  }) async {
    throw StateError('injected capture failure');
  }
}

/// Simulates a locked prior undo folder: invalidate fails, live snap remains.
class _ThrowOnInvalidateStore extends BulkFillInUndoSnapshotStore {
  _ThrowOnInvalidateStore({required super.root});

  @override
  Future<void> invalidate() async {
    throw StateError('injected invalidate failure (locked)');
  }
}

/// In-memory undo snapshot for widget tests (avoids dart:io under fake-async).
class _MemoryUndoStore extends BulkFillInUndoSnapshotStore {
  _MemoryUndoStore({required super.root});

  var _has = false;
  final _buildBlobs = <String, Uint8List>{};
  final _priorPlans = <String, Uint8List?>{};

  @override
  Future<bool> hasSnapshot() async => _has;

  @override
  Future<void> invalidate() async {
    _has = false;
    _buildBlobs.clear();
    _priorPlans.clear();
  }

  @override
  Future<void> capture({
    required Map<String, Uint8List> buildBlobs,
    required Map<String, Uint8List?> priorPlanBlobs,
  }) async {
    _buildBlobs
      ..clear()
      ..addAll({for (final e in buildBlobs.entries) e.key.trim(): e.value});
    _priorPlans
      ..clear()
      ..addAll({for (final e in priorPlanBlobs.entries) e.key.trim(): e.value});
    _has = true;
  }

  @override
  Future<BulkFillInUndoRestorePayload> loadRestorePayload() async {
    if (!_has) {
      throw BulkFillInUndoSnapshotException('no bulk undo snapshot present');
    }
    return BulkFillInUndoRestorePayload(
      buildBlobs: Map<String, Uint8List>.unmodifiable(_buildBlobs),
      priorPlanBlobs: Map<String, Uint8List?>.unmodifiable(_priorPlans),
    );
  }

  @override
  Future<Map<String, Uint8List>> restorePlansAndBuilds({
    required FillInMissingListStore fillInStore,
    Set<String>? onlyIds,
  }) async {
    final entries = onlyIds == null
        ? _priorPlans.entries
        : _priorPlans.entries.where((e) => onlyIds.contains(e.key.trim()));
    for (final entry in entries) {
      final bytes = entry.value;
      if (bytes == null) {
        await fillInStore.clearBuild(entry.key);
        continue;
      }
      final decoded = jsonDecode(utf8.decode(bytes));
      if (decoded is! Map<String, dynamic>) {
        throw StateError('bad plan blob');
      }
      await fillInStore.saveBuildPlan(
        FillInSavedBuildPlan.fromJson(entry.key, decoded),
      );
    }
    if (onlyIds == null) {
      return Map<String, Uint8List>.unmodifiable(_buildBlobs);
    }
    return Map<String, Uint8List>.unmodifiable({
      for (final e in _buildBlobs.entries)
        if (onlyIds.contains(e.key.trim())) e.key: e.value,
    });
  }
}

/// Memory undo; set [failNextCapture] after seeding a prior snapshot (N1).
class _ThrowOnCaptureMemoryStore extends _MemoryUndoStore {
  _ThrowOnCaptureMemoryStore({required super.root});

  var failNextCapture = false;

  @override
  Future<void> capture({
    required Map<String, Uint8List> buildBlobs,
    required Map<String, Uint8List?> priorPlanBlobs,
  }) async {
    if (failNextCapture) {
      throw StateError('injected capture failure');
    }
    return super.capture(
      buildBlobs: buildBlobs,
      priorPlanBlobs: priorPlanBlobs,
    );
  }
}

/// Memory undo with prior snap that stays put when invalidate throws (widget).
class _ThrowOnInvalidateMemoryStore extends _MemoryUndoStore {
  _ThrowOnInvalidateMemoryStore({required super.root});

  @override
  Future<void> invalidate() async {
    throw StateError('injected invalidate failure (locked)');
  }
}

/// Delegates capture/invalidate to [inner]; [hasSnapshot] always throws (S2).
class _HasSnapshotThrowsAfterCapture extends BulkFillInUndoSnapshotStore {
  _HasSnapshotThrowsAfterCapture({
    required super.root,
    required this.inner,
  });

  final _MemoryUndoStore inner;

  @override
  Future<bool> hasSnapshot() async {
    throw StateError('injected hasSnapshot failure');
  }

  @override
  Future<void> invalidate() => inner.invalidate();

  @override
  Future<void> capture({
    required Map<String, Uint8List> buildBlobs,
    required Map<String, Uint8List?> priorPlanBlobs,
  }) {
    return inner.capture(
      buildBlobs: buildBlobs,
      priorPlanBlobs: priorPlanBlobs,
    );
  }
}

Future<void> _openBulkDialogAndWaitForDryRun(WidgetTester tester) async {
  await tester.tap(find.byKey(const Key('open_bulk')));
  // Dry-run is CPU/async without long disk waits when caches are injected.
  for (var i = 0; i < 20; i++) {
    await tester.pump(const Duration(milliseconds: 1));
    if (find.byKey(const Key('bulk_fill_in_confirm')).evaluate().isNotEmpty) {
      return;
    }
  }
  fail('Bulk Fill In dry-run never showed Confirm');
}

Future<void> _pumpUntilBulkFillSettled(WidgetTester tester) async {
  for (var i = 0; i < 40; i++) {
    await tester.pump(const Duration(milliseconds: 1));
    if (find.byKey(const Key('bulk_fill_in_cancel_apply')).evaluate().isEmpty) {
      return;
    }
  }
  fail('Bulk Fill In dialog stayed in applying too long');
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
    final probe = BulkFillInNetworkProbe();
    // Prove the probe increments when a network path is exercised.
    await expectLater(probe.send(), throwsA(isA<StateError>()));
    expect(probe.sent, 1);
    probe.sent = 0;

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
    // Pre-run independent copy — not the same object as the live library entry.
    final outBeforeBytes = encodeMockBuildSnapshot(
      decodeMockBuildSnapshot(encodeMockBuildSnapshot(outOfScope)),
    );

    final engine = BulkFillInEngine(
      loadCaches: () async => FillInCacheLoadResult.ok(_richInventory()),
      fillInStore: FillInMissingListStore(root: root),
      undoSnapshot: BulkFillInUndoSnapshotStore(root: root),
      random: Random(7),
      networkProbe: probe,
    );

    final library = <String, MockBuild>{
      'in_scope': fillable,
      'out_of_scope': outOfScope,
    };

    final dry = await engine.dryRun(
      buildIds: const ['in_scope'],
      buildsById: Map<String, MockBuild>.from(library),
      filtered: true,
    );

    MockBuild? updatedInScope;
    await engine.apply(
      dryRun: dry,
      onBuildUpdated: (b) {
        library[b.id] = b;
        if (b.id == 'in_scope') updatedInScope = b;
        if (b.id == 'out_of_scope') {
          fail('out_of_scope build must never be updated');
        }
      },
    );

    expect(dry.report.scopeTotal, 1);
    expect(updatedInScope, isNot(equals(null)));
    expect(
      encodeMockBuildSnapshot(library['out_of_scope']!),
      orderedEquals(outBeforeBytes),
      reason: 'unfiltered / out-of-scope build must be byte-unchanged vs pre-run copy',
    );
    expect(probe.sent, 0);
    expect(identical(library['out_of_scope'], outOfScope), isTrue);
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
    final plan = await planFillInForBuild(
      build: pinned,
      loadCaches: () async => FillInCacheLoadResult.ok(inventory),
      existingPlan: existing,
      random: Random(11),
    );
    expect(plan, isNot(equals(null)));
    final helmet = [
      for (final d in plan!.diffs)
        if (d.slot == EquipmentSlot.helmet) d,
    ];
    expect(helmet, isNot(isEmpty));
    expect(helmet.single.applyLabel.toLowerCase(), 'pinned helmet name');
    expect(helmet.single.applyLabel.toLowerCase() == 'techsec helmet', isFalse);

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
    expect(dry.report.rows, isNot(isEmpty));
    // Negative: bulk must not invent a would-fill that re-rolls the pin label.
    if (dry.planned['pinned'] != null) {
      final bulkHelmet = [
        for (final d in dry.planned['pinned']!.planResult.diffs)
          if (d.slot == EquipmentSlot.helmet) d,
      ];
      expect(bulkHelmet, isNot(isEmpty));
      expect(bulkHelmet.single.applyLabel.toLowerCase(), 'pinned helmet name');
      expect(
        bulkHelmet.single.applyLabel.toLowerCase() == 'techsec helmet',
        isFalse,
      );
    }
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
    final undoWouldFill = dry.report.wouldFill;
    expect(undoWouldFill, isNot(equals(0)));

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
    final cancelWouldFill = dry.report.wouldFill;
    expect(cancelWouldFill, greaterThan(1));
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

  test('skeptic_bulk_fill_in_stale_id_name_skips_write', () async {
    final a = _emptyishBuild(id: 'matrix_0', name: 'Original Name');
    final engine = BulkFillInEngine(
      loadCaches: () async => FillInCacheLoadResult.ok(_richInventory()),
      fillInStore: FillInMissingListStore(root: root),
      undoSnapshot: BulkFillInUndoSnapshotStore(root: root),
      random: Random(13),
    );
    final dry = await engine.dryRun(
      buildIds: const ['matrix_0'],
      buildsById: {'matrix_0': a},
      filtered: false,
    );
    final staleWouldFill = dry.report.wouldFill;
    expect(staleWouldFill > 0, equals(true));

    final summary = await engine.apply(
      dryRun: dry,
      onBuildUpdated: (_) => fail('must not write when live name mismatches'),
      resolveLiveBuild: (_) => _emptyishBuild(
        id: 'matrix_0',
        name: 'Moved Matrix Row',
      ),
    );
    expect(summary.filled, 0);
    expect(summary.skippedStaleBuildIds, ['matrix_0']);
    expect(await FillInMissingListStore(root: root).loadForBuild('matrix_0'),
        isNull);
  });

  test('skeptic_bulk_fill_in_unsafe_ids_skipped_negative_path', () async {
    final engine = BulkFillInEngine(
      loadCaches: () async => FillInCacheLoadResult.ok(_richInventory()),
      fillInStore: FillInMissingListStore(root: root),
      undoSnapshot: BulkFillInUndoSnapshotStore(root: root),
      random: Random(2),
    );
    final dry = await engine.dryRun(
      buildIds: const ['../x', r'a\b', 'safe_id'],
      buildsById: {
        '../x': _emptyishBuild(id: '../x', name: 'Bad'),
        r'a\b': _emptyishBuild(id: r'a\b', name: 'Bad2'),
        'safe_id': _emptyishBuild(id: 'safe_id', name: 'Ok'),
      },
      filtered: false,
    );
    expect(
      dry.report.rows
          .where((r) => r.buildId == '../x' || r.buildId == r'a\b')
          .every((r) => r.outcome == BulkFillInOutcome.skipped),
      isTrue,
    );
    expect(dry.planned.containsKey('../x'), isFalse);
    expect(dry.planned.containsKey(r'a\b'), isFalse);
  });

  test('skeptic_bulk_fill_in_apply_save_fail_snapshot_undo_byte_equal',
      () async {
    final a = _emptyishBuild(id: 'e1', name: 'First');
    final b = _emptyishBuild(id: 'e2', name: 'Second');
    final beforeA = encodeMockBuildSnapshot(a);
    final beforeB = encodeMockBuildSnapshot(b);
    final throwingStore = _ThrowOnSaveNStore(root: root, throwOnSaveN: 2);
    final undo = BulkFillInUndoSnapshotStore(root: root);
    final engine = BulkFillInEngine(
      loadCaches: () async => FillInCacheLoadResult.ok(_richInventory()),
      fillInStore: throwingStore,
      undoSnapshot: undo,
      random: Random(17),
    );
    final dry = await engine.dryRun(
      buildIds: const ['e1', 'e2'],
      buildsById: {'e1': a, 'e2': b},
      filtered: false,
    );
    final saveFailWouldFill = dry.report.wouldFill;
    expect(saveFailWouldFill, greaterThan(1));
    final library = <String, MockBuild>{'e1': a, 'e2': b};
    await expectLater(
      engine.apply(
        dryRun: dry,
        onBuildUpdated: (build) => library[build.id] = build,
      ),
      throwsA(isA<StateError>()),
    );
    expect(throwingStore.saveCount, equals(2));
    final snapAfterSaveFail = await undo.hasSnapshot();
    expect(snapAfterSaveFail, equals(true));
    await engine.undo(onBuildRestored: (build) => library[build.id] = build);
    expect(encodeMockBuildSnapshot(library['e1']!), orderedEquals(beforeA));
    expect(encodeMockBuildSnapshot(library['e2']!), orderedEquals(beforeB));
  });

  test('skeptic_bulk_fill_in_apply_capture_fail_zero_plan_writes', () async {
    final a = _emptyishBuild(id: 'cap1', name: 'Capture');
    final fillStore = FillInMissingListStore(root: root);
    final prior = BulkFillInUndoSnapshotStore(root: root);
    await prior.capture(
      buildBlobs: {
        'old': encodeMockBuildSnapshot(_emptyishBuild(id: 'old', name: 'Old')),
      },
      priorPlanBlobs: {'old': null},
    );
    final priorSnapBeforeCaptureFail = await prior.hasSnapshot();
    expect(priorSnapBeforeCaptureFail, isTrue);

    final engine = BulkFillInEngine(
      loadCaches: () async => FillInCacheLoadResult.ok(_richInventory()),
      fillInStore: fillStore,
      undoSnapshot: _ThrowOnCaptureStore(root: root),
      random: Random(19),
    );
    final dry = await engine.dryRun(
      buildIds: const ['cap1'],
      buildsById: {'cap1': a},
      filtered: false,
    );
    final captureFailWouldFill = dry.report.wouldFill;
    expect(captureFailWouldFill, isNot(equals(0)));
    await expectLater(
      engine.apply(
        dryRun: dry,
        onBuildUpdated: (_) => fail('must not update after capture failure'),
      ),
      throwsA(isA<StateError>()),
    );
    expect(await fillStore.loadForBuild('cap1'), isNull);
    expect(await File(root.fillInMissingByBuildPath).exists(), isFalse);
    // N1: invalidate cleared the earlier snapshot before capture threw.
    final afterFail = await BulkFillInUndoSnapshotStore(root: root).hasSnapshot();
    expect(afterFail, equals(false));
  });

  test('skeptic_bulk_fill_in_undo_only_applied_skips_stale_name', () async {
    final a = _emptyishBuild(id: 'ua', name: 'Apply A');
    final b = _emptyishBuild(id: 'ub', name: 'Apply B');
    final beforeA = encodeMockBuildSnapshot(a);
    final beforeB = encodeMockBuildSnapshot(b);
    final store = FillInMissingListStore(root: root);
    final engine = BulkFillInEngine(
      loadCaches: () async => FillInCacheLoadResult.ok(_richInventory()),
      fillInStore: store,
      undoSnapshot: BulkFillInUndoSnapshotStore(root: root),
      random: Random(21),
    );
    final dry = await engine.dryRun(
      buildIds: const ['ua', 'ub'],
      buildsById: {'ua': a, 'ub': b},
      filtered: false,
    );
    expect(dry.report.wouldFill, greaterThan(1));
    final cancel = BulkFillInCancelToken();
    final library = <String, MockBuild>{'ua': a, 'ub': b};
    final summary = await engine.apply(
      dryRun: dry,
      onBuildUpdated: (build) => library[build.id] = build,
      cancel: cancel,
      yieldBetweenBuilds: () async => cancel.cancel(),
    );
    expect(summary.appliedBuildIds, isNot(isEmpty));
    expect(summary.appliedBuildIds.length < 2, equals(true));
    final appliedId = summary.appliedBuildIds.single;
    expect(appliedId, equals('ua'));
    expect(
      encodeMockBuildSnapshot(library['ua']!),
      isNot(orderedEquals(beforeA)),
    );
    // Unapplied id stays untouched while applied is eligible for Undo.
    final unappliedBytesAfterPartial = encodeMockBuildSnapshot(library['ub']!);
    expect(unappliedBytesAfterPartial, orderedEquals(beforeB));

    final restoredEligible = <String>[];
    await engine.undo(
      onBuildRestored: (build) {
        library[build.id] = build;
        restoredEligible.add(build.id);
      },
      resolveLiveBuild: (id) => library[id],
    );
    expect(restoredEligible, equals(['ua']));
    expect(encodeMockBuildSnapshot(library['ua']!), orderedEquals(beforeA));
    final unappliedBytesAfterUndo = encodeMockBuildSnapshot(library['ub']!);
    expect(unappliedBytesAfterUndo, orderedEquals(beforeB));

    // Re-apply once; live name drift for the applied id — Undo must skip it.
    final cancel2 = BulkFillInCancelToken();
    final summary2 = await engine.apply(
      dryRun: dry,
      onBuildUpdated: (build) => library[build.id] = build,
      cancel: cancel2,
      yieldBetweenBuilds: () async => cancel2.cancel(),
    );
    final applied2 = summary2.appliedBuildIds.single;
    final mutatedApplied = encodeMockBuildSnapshot(library[applied2]!);
    final restoredStale = <String>[];
    await engine.undo(
      onBuildRestored: (build) => restoredStale.add(build.id),
      resolveLiveBuild: (id) {
        if (id == applied2) {
          return _emptyishBuild(id: applied2, name: 'Renamed Live');
        }
        return library[id];
      },
    );
    expect(restoredStale.contains(applied2), isFalse);
    expect(
      encodeMockBuildSnapshot(library[applied2]!),
      orderedEquals(mutatedApplied),
    );
  });

  test('skeptic_bulk_fill_in_trim_ids_match_capture', () async {
    final build = _emptyishBuild(id: 'trim_me', name: 'Trim');
    final snap = BulkFillInUndoSnapshotStore(root: root);
    final engine = BulkFillInEngine(
      loadCaches: () async => FillInCacheLoadResult.ok(_richInventory()),
      fillInStore: FillInMissingListStore(root: root),
      undoSnapshot: snap,
      random: Random(23),
    );
    final dry = await engine.dryRun(
      buildIds: const ['  trim_me  '],
      buildsById: {'trim_me': build},
      filtered: false,
    );
    expect(dry.report.rows.single.buildId, equals('trim_me'));
    expect(dry.planned.containsKey('trim_me'), isNot(equals(false)));
    expect(dry.planned.containsKey('  trim_me  '), isFalse);

    final summary = await engine.apply(
      dryRun: dry,
      onBuildUpdated: (_) {},
    );
    expect(summary.appliedBuildIds, equals(['trim_me']));
    expect(engine.captureSucceededThisRun, equals(true));
    final manifest = jsonDecode(
      utf8.decode(await File(snap.manifestPath).readAsBytes()),
    ) as Map<String, dynamic>;
    expect(manifest['buildIds'], equals(['trim_me']));
    expect(await File(snap.buildSnapshotPath('trim_me')).exists(), equals(true));
    expect(await File(snap.buildSnapshotPath('  trim_me  ')).exists(), isFalse);
  });

  test('skeptic_bulk_fill_in_invalidate_throw_no_undo_noop', () async {
    final prior = BulkFillInUndoSnapshotStore(root: root);
    final oldBuild = _emptyishBuild(id: 'old', name: 'Prior Run');
    final oldBytes = encodeMockBuildSnapshot(oldBuild);
    await prior.capture(
      buildBlobs: {'old': oldBytes},
      priorPlanBlobs: {'old': null},
    );
    final fillStore = FillInMissingListStore(root: root);
    await fillStore.saveBuildPlan(
      const FillInSavedBuildPlan(buildId: 'curr', missing: ['Helmet']),
    );
    final planBefore = encodeFillInPlanSnapshot(
      (await fillStore.loadForBuild('curr'))!,
    );
    final liveBuild = _emptyishBuild(id: 'curr', name: 'Current');
    final buildBefore = encodeMockBuildSnapshot(liveBuild);

    final engine = BulkFillInEngine(
      loadCaches: () async => FillInCacheLoadResult.ok(_richInventory()),
      fillInStore: fillStore,
      undoSnapshot: _ThrowOnInvalidateStore(root: root),
      random: Random(31),
    );
    final dry = await engine.dryRun(
      buildIds: const ['curr'],
      buildsById: {'curr': liveBuild},
      filtered: false,
    );
    expect(dry.report.wouldFill, isNot(equals(0)));
    await expectLater(
      engine.apply(
        dryRun: dry,
        onBuildUpdated: (_) => fail('must not write when invalidate fails'),
      ),
      throwsA(isA<StateError>()),
    );
    final captureFlagAfterInvalidateFail = engine.captureSucceededThisRun;
    expect(captureFlagAfterInvalidateFail, isFalse);
    // Old snapshot still on disk, but Undo must not be offered / must no-op.
    final leftoverPriorAfterInvalidateFail = await prior.hasSnapshot();
    expect(leftoverPriorAfterInvalidateFail, isTrue);
    final restored = <String>[];
    await engine.undo(
      onBuildRestored: (b) => restored.add(b.id),
    );
    expect(restored, isEmpty);
    expect(
      encodeFillInPlanSnapshot((await fillStore.loadForBuild('curr'))!),
      orderedEquals(planBefore),
    );
    expect(encodeMockBuildSnapshot(liveBuild), orderedEquals(buildBefore));
  });

  testWidgets(
      'skeptic_bulk_fill_in_dialog_save_fail_offers_undo_byte_equal',
      (tester) async {
    final a = _emptyishBuild(id: 'd1', name: 'First');
    final b = _emptyishBuild(id: 'd2', name: 'Second');
    final beforeA = encodeMockBuildSnapshot(a);
    final beforeB = encodeMockBuildSnapshot(b);
    final throwingStore = _MemoryFillInStore(root: root, throwOnSaveN: 2);
    final controller = BuildsMockController(
      fixture: BuildsMockFixture(
        sets: const [MockArmorSet(id: 's1', name: 'Set')],
        builds: [a, b],
        held: const [],
        swaps: const [],
      ),
      showMockBanner: false,
    );
    addTearDown(controller.dispose);

    final engine = BulkFillInEngine(
      loadCaches: () async => FillInCacheLoadResult.ok(_richInventory()),
      fillInStore: throwingStore,
      undoSnapshot: _MemoryUndoStore(root: root),
      random: Random(17),
    );

    await tester.pumpWidget(
      MaterialApp(
        theme: testMaterialTheme(),
        home: Builder(
          builder: (context) {
            return Scaffold(
              body: TextButton(
                key: const Key('open_bulk'),
                onPressed: () {
                  showBulkFillInDialog(
                    context: context,
                    controller: controller,
                    engine: engine,
                    frozenBuildIds: const ['d1', 'd2'],
                    filtered: false,
                  );
                },
                child: const Text('Open'),
              ),
            );
          },
        ),
      ),
    );
    await _openBulkDialogAndWaitForDryRun(tester);

    final saveFailDialog = find.byKey(const Key('bulk_fill_in_dialog'));
    expect(saveFailDialog.evaluate().length, equals(1));
    expect(find.textContaining('Confirm Fill In ('), findsOneWidget);
    final confirmText =
        (find.textContaining('Confirm Fill In (').evaluate().single.widget
                as Text)
            .data!;
    expect(confirmText.contains('(0)'), isFalse, reason: confirmText);
    final confirm = find.byKey(const Key('bulk_fill_in_confirm'));
    expect(tester.widget<FilledButton>(confirm).onPressed, isNot(equals(null)));
    await tester.tap(confirm);
    await _pumpUntilBulkFillSettled(tester);

    final saveFailError = find.byKey(const Key('bulk_fill_in_error'));
    final saveFailClose = find.byKey(const Key('bulk_fill_in_close'));
    expect(saveFailError.evaluate().length, equals(1));
    expect(saveFailClose.evaluate().length, equals(1));
    expect(find.byKey(const Key('bulk_fill_in_undo')), findsOneWidget);
    expect(throwingStore.saveCount, isNot(equals(1)));
    expect(throwingStore.saveCount > 1, equals(true));

    await tester.tap(find.byKey(const Key('bulk_fill_in_undo')));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 1));

    final restored = {
      for (final build in controller.fixture.builds) build.id: build,
    };
    expect(encodeMockBuildSnapshot(restored['d1']!), orderedEquals(beforeA));
    expect(encodeMockBuildSnapshot(restored['d2']!), orderedEquals(beforeB));

    await tester.tap(find.byKey(const Key('bulk_fill_in_close')));
    for (var i = 0; i < 20; i++) {
      await tester.pump(const Duration(milliseconds: 50));
      if (find.byKey(const Key('bulk_fill_in_dialog')).evaluate().isEmpty) {
        break;
      }
    }
    final dialogGoneAfterSaveFail =
        find.byKey(const Key('bulk_fill_in_dialog')).evaluate();
    expect(dialogGoneAfterSaveFail, isEmpty);
  });

  testWidgets(
      'skeptic_bulk_fill_in_dialog_capture_fail_zero_plan_writes',
      (tester) async {
    final a = _emptyishBuild(id: 'c_fail', name: 'Capture Fail');
    final fillStore = _MemoryFillInStore(root: root);
    final undoStore = _ThrowOnCaptureMemoryStore(root: root);
    // Prior successful run left a snapshot; Confirm must not offer that Undo.
    await undoStore.capture(
      buildBlobs: {
        'old': encodeMockBuildSnapshot(
          _emptyishBuild(id: 'old', name: 'Prior'),
        ),
      },
      priorPlanBlobs: {'old': null},
    );
    final seededPriorBeforeCaptureFail = await undoStore.hasSnapshot();
    expect(seededPriorBeforeCaptureFail, isTrue);
    undoStore.failNextCapture = true;

    final controller = BuildsMockController(
      fixture: BuildsMockFixture(
        sets: const [MockArmorSet(id: 's1', name: 'Set')],
        builds: [a],
        held: const [],
        swaps: const [],
      ),
      showMockBanner: false,
    );
    addTearDown(controller.dispose);

    final engine = BulkFillInEngine(
      loadCaches: () async => FillInCacheLoadResult.ok(_richInventory()),
      fillInStore: fillStore,
      undoSnapshot: undoStore,
      random: Random(19),
    );

    await tester.pumpWidget(
      MaterialApp(
        theme: testMaterialTheme(),
        home: Builder(
          builder: (context) {
            return Scaffold(
              body: TextButton(
                key: const Key('open_bulk'),
                onPressed: () {
                  showBulkFillInDialog(
                    context: context,
                    controller: controller,
                    engine: engine,
                    frozenBuildIds: const ['c_fail'],
                    filtered: false,
                  );
                },
                child: const Text('Open'),
              ),
            );
          },
        ),
      ),
    );
    await _openBulkDialogAndWaitForDryRun(tester);
    await tester.tap(find.byKey(const Key('bulk_fill_in_confirm')));
    await _pumpUntilBulkFillSettled(tester);

    final captureFailError = find.byKey(const Key('bulk_fill_in_error'));
    final captureFailClose = find.byKey(const Key('bulk_fill_in_close'));
    expect(captureFailError.evaluate().length, equals(1));
    expect(captureFailClose.evaluate().isEmpty, isFalse);
    // N1: prior snapshot invalidated; do not override hasSnapshot in this path.
    final captureFailUndo = find.byKey(const Key('bulk_fill_in_undo'));
    expect(captureFailUndo, findsNothing);
    final snapAfterCaptureFail = await undoStore.hasSnapshot();
    expect(snapAfterCaptureFail, isFalse);
    expect(fillStore.saveCount, equals(0));
    expect(await fillStore.loadForBuild('c_fail'), isNull);
  });

  testWidgets(
      'skeptic_bulk_fill_in_dialog_invalidate_fail_no_undo',
      (tester) async {
    final a = _emptyishBuild(id: 'inv1', name: 'Invalidate Fail');
    final undoStore = _ThrowOnInvalidateMemoryStore(root: root);
    await undoStore.capture(
      buildBlobs: {
        'old': encodeMockBuildSnapshot(
          _emptyishBuild(id: 'old', name: 'Prior'),
        ),
      },
      priorPlanBlobs: {'old': null},
    );
    final fillStore = _MemoryFillInStore(root: root);
    final engine = BulkFillInEngine(
      loadCaches: () async => FillInCacheLoadResult.ok(_richInventory()),
      fillInStore: fillStore,
      undoSnapshot: undoStore,
      random: Random(37),
    );
    final controller = BuildsMockController(
      fixture: BuildsMockFixture(
        sets: const [MockArmorSet(id: 's1', name: 'Set')],
        builds: [a],
        held: const [],
        swaps: const [],
      ),
      showMockBanner: false,
    );
    addTearDown(controller.dispose);

    await tester.pumpWidget(
      MaterialApp(
        theme: testMaterialTheme(),
        home: Builder(
          builder: (context) {
            return Scaffold(
              body: TextButton(
                key: const Key('open_bulk'),
                onPressed: () {
                  showBulkFillInDialog(
                    context: context,
                    controller: controller,
                    engine: engine,
                    frozenBuildIds: const ['inv1'],
                    filtered: false,
                  );
                },
                child: const Text('Open'),
              ),
            );
          },
        ),
      ),
    );
    await _openBulkDialogAndWaitForDryRun(tester);
    await tester.tap(find.byKey(const Key('bulk_fill_in_confirm')));
    await _pumpUntilBulkFillSettled(tester);

    final invalidateFailError = find.byKey(const Key('bulk_fill_in_error'));
    final invalidateFailClose = find.byKey(const Key('bulk_fill_in_close'));
    final invalidateFailUndo = find.byKey(const Key('bulk_fill_in_undo'));
    expect(invalidateFailError.evaluate().length, equals(1));
    expect(invalidateFailClose.evaluate().length, equals(1));
    expect(invalidateFailUndo, findsNothing);
    final captureFlagDialogInvalidateFail = engine.captureSucceededThisRun;
    expect(captureFlagDialogInvalidateFail, isFalse);
    // Prior snap still present (invalidate never cleared it).
    final leftoverSnapDialogInvalidateFail = await undoStore.hasSnapshot();
    expect(leftoverSnapDialogInvalidateFail, isTrue);
  });

  testWidgets(
      'skeptic_bulk_fill_in_dialog_hasSnapshot_throw_still_closes',
      (tester) async {
    final a = _emptyishBuild(id: 'hs1', name: 'HasSnap');
    final fillStore = _MemoryFillInStore(root: root, throwOnSaveN: 1);
    final boomUndo = _MemoryUndoStore(root: root);
    // After capture succeeds, hasSnapshot throws — dialog must still leave applying.
    final engine = BulkFillInEngine(
      loadCaches: () async => FillInCacheLoadResult.ok(_richInventory()),
      fillInStore: fillStore,
      undoSnapshot: _HasSnapshotThrowsAfterCapture(root: root, inner: boomUndo),
      random: Random(29),
    );
    final controller = BuildsMockController(
      fixture: BuildsMockFixture(
        sets: const [MockArmorSet(id: 's1', name: 'Set')],
        builds: [a],
        held: const [],
        swaps: const [],
      ),
      showMockBanner: false,
    );
    addTearDown(controller.dispose);

    await tester.pumpWidget(
      MaterialApp(
        theme: testMaterialTheme(),
        home: Builder(
          builder: (context) {
            return Scaffold(
              body: TextButton(
                key: const Key('open_bulk'),
                onPressed: () {
                  showBulkFillInDialog(
                    context: context,
                    controller: controller,
                    engine: engine,
                    frozenBuildIds: const ['hs1'],
                    filtered: false,
                  );
                },
                child: const Text('Open'),
              ),
            );
          },
        ),
      ),
    );
    await _openBulkDialogAndWaitForDryRun(tester);
    await tester.tap(find.byKey(const Key('bulk_fill_in_confirm')));
    await _pumpUntilBulkFillSettled(tester);

    final hasSnapThrowError = find.byKey(const Key('bulk_fill_in_error'));
    final hasSnapThrowClose = find.byKey(const Key('bulk_fill_in_close'));
    expect(hasSnapThrowError.evaluate().length, equals(1));
    expect(hasSnapThrowClose.evaluate().length, equals(1));
    expect(find.byKey(const Key('bulk_fill_in_cancel_apply')), findsNothing);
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
    final toggleOnButton = find.byKey(const Key('builds_mock_bulk_fill_in'));
    expect(toggleOnButton.evaluate().length, equals(1));
    expect(find.text('Fill In all builds'), findsOneWidget);

    controller.setQuery('no-match-zzzz');
    await tester.pump();
    expect(find.textContaining('filtered builds'), findsOneWidget);
  });

  testWidgets(
      'skeptic_bulk_fill_in_open_rechecks_settings_flag_negative',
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

    var recheckCalls = 0;
    await tester.pumpWidget(
      MaterialApp(
        theme: testMaterialTheme(),
        home: BuildsMockPage(
          controller: controller,
          storageRoot: root,
          bulkFillInEnabled: true,
          // AppBar prop says ON; on-open recheck says OFF.
          bulkFillInEnabledRecheck: () async {
            recheckCalls++;
            return false;
          },
          fillInCacheLoader: () async =>
              FillInCacheLoadResult.ok(_richInventory()),
        ),
      ),
    );
    await tester.pump();
    final recheckButton = find.byKey(const Key('builds_mock_bulk_fill_in'));
    expect(recheckButton.evaluate().length, equals(1));
    await tester.tap(recheckButton);
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 1));

    expect(recheckCalls, greaterThan(0));
    final blockedDialog = find.byKey(const Key('bulk_fill_in_dialog'));
    expect(blockedDialog.evaluate(), isEmpty);
    expect(find.byKey(const Key('bulk_fill_in_disabled_snack')), findsOneWidget);
  });

  test('skeptic_bulk_fill_in_no_bungie_client_use', () {
    final engineFile = File(
      'lib/fill_in/bulk_fill_in_engine.dart',
    );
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
