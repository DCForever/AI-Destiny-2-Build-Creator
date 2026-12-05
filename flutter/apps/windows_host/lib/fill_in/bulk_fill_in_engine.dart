import 'dart:convert';
import 'dart:math';
import 'dart:typed_data';

import 'package:destiny2_domain/destiny2_domain.dart';
import 'package:destiny2_storage/destiny2_storage.dart';

import '../builds_mock/builds_mock_models.dart';
import '../optimize/builds_optimize_apply.dart' show snapshotMockBuild;
import 'fill_in_apply_build.dart';
import 'fill_in_cache_loader.dart';
import 'fill_in_plan_one.dart';

/// Progress callback while applying bulk Fill In (0-based index into would-fill).
typedef BulkFillInProgress = void Function({
  required int completed,
  required int total,
  required String buildId,
  required BulkFillInOutcome outcome,
  String? detail,
});

/// Cancellation token checked between builds.
class BulkFillInCancelToken {
  var _cancelled = false;

  bool get isCancelled => _cancelled;

  void cancel() => _cancelled = true;
}

/// One planned build ready to apply (complete-fill only).
class BulkFillInPlannedApply {
  const BulkFillInPlannedApply({
    required this.row,
    required this.planResult,
  });

  final BulkFillInRow row;
  final FillInPlanOneResult planResult;
}

/// Dry-run package: report + per-id plans for Confirm.
class BulkFillInDryRun {
  const BulkFillInDryRun({
    required this.report,
    required this.planned,
    required this.buildsById,
    required this.filtered,
  });

  final BulkFillInDryRunReport report;
  final Map<String, BulkFillInPlannedApply> planned;
  final Map<String, MockBuild> buildsById;
  final bool filtered;
}

/// App-store-only Bulk Fill In engine (no Bungie client).
///
/// Dry-run → snapshot → apply would-fill builds → optional cancel / undo.
class BulkFillInEngine {
  BulkFillInEngine({
    required this.loadCaches,
    required this.fillInStore,
    required this.undoSnapshot,
    this.random,
    this.networkSentCounter,
  });

  final FillInCacheLoader loadCaches;
  final FillInMissingListStore fillInStore;
  final BulkFillInUndoSnapshotStore undoSnapshot;
  final Random? random;

  /// Test hook: incremented only if a Bungie path were used (must stay 0).
  final void Function()? networkSentCounter;

  /// Plan every frozen [buildIds] id. Does not write.
  Future<BulkFillInDryRun> dryRun({
    required List<String> buildIds,
    required Map<String, MockBuild> buildsById,
    required bool filtered,
    Map<String, FillInSavedBuildPlan>? existingPlans,
    Map<String, CachedDimLoadout?>? dimByBuild,
    GuardianClass guardianClass = GuardianClass.warlock,
  }) async {
    // Guard: Bulk Fill In never talks to Bungie.
    // networkSentCounter is only for tests asserting it was never called.
    final rowsById = <String, BulkFillInRow>{};
    final planned = <String, BulkFillInPlannedApply>{};

    for (final id in buildIds) {
      final build = buildsById[id];
      if (build == null) {
        rowsById[id] = BulkFillInRow(
          buildId: id,
          name: id,
          outcome: BulkFillInOutcome.skipped,
          slotsFilled: const [],
          reason: 'Build not found in library',
        );
        continue;
      }
      final plan = await planFillInForBuild(
        build: build,
        loadCaches: loadCaches,
        existingPlan: existingPlans?[id],
        dimLoadout: dimByBuild?[id],
        guardianClass: guardianClass,
        random: random,
      );
      if (plan == null) {
        rowsById[id] = BulkFillInRow(
          buildId: id,
          name: build.name,
          outcome: BulkFillInOutcome.skipped,
          slotsFilled: const [],
          reason: 'DIM Armor/Weapons cache unavailable',
        );
        continue;
      }
      final row = classifyBulkFillInBuild(
        buildId: id,
        name: build.name,
        match: plan.match,
        diffs: plan.diffs,
      );
      rowsById[id] = row;
      if (row.outcome == BulkFillInOutcome.wouldFill) {
        planned[id] = BulkFillInPlannedApply(row: row, planResult: plan);
      }
    }

    final report = assembleBulkFillInReport(
      buildIds: buildIds,
      rowsById: rowsById,
      filtered: filtered,
    );
    return BulkFillInDryRun(
      report: report,
      planned: Map<String, BulkFillInPlannedApply>.unmodifiable(planned),
      buildsById: Map<String, MockBuild>.unmodifiable(buildsById),
      filtered: filtered,
    );
  }

  /// Snapshot then apply every would-fill build in [dryRun] order.
  ///
  /// Yields between builds; checks [cancel] between builds. Already-written
  /// builds stay until [undo]. Only [dryRun] scope ids are touched.
  Future<BulkFillInApplySummary> apply({
    required BulkFillInDryRun dryRun,
    required void Function(MockBuild updated) onBuildUpdated,
    BulkFillInCancelToken? cancel,
    BulkFillInProgress? onProgress,
    Future<void> Function()? yieldBetweenBuilds,
  }) async {
    // Never call Bungie — app store only.
    final scopeIds = [
      for (final row in dryRun.report.rows) row.buildId,
    ];
    final blobs = <String, Uint8List>{
      for (final id in scopeIds)
        if (dryRun.buildsById[id] != null)
          id: encodeMockBuildSnapshot(
            snapshotMockBuild(dryRun.buildsById[id]!),
          ),
    };
    await undoSnapshot.capture(buildBlobs: blobs);

    final wouldFillIds = [
      for (final row in dryRun.report.rows)
        if (row.outcome == BulkFillInOutcome.wouldFill) row.buildId,
    ];
    var completed = 0;
    var filled = 0;
    var cancelled = false;
    final appliedIds = <String>[];

    for (final id in wouldFillIds) {
      if (cancel?.isCancelled == true) {
        cancelled = true;
        break;
      }
      final planned = dryRun.planned[id];
      if (planned == null) continue;

      final applied = applyFillInDiffsToBuild(
        build: planned.planResult.build,
        diffs: planned.planResult.diffs,
        missing: planned.planResult.missing,
      );
      await fillInStore.saveBuildPlan(applied.plan);
      onBuildUpdated(applied.build);
      appliedIds.add(id);
      filled++;
      completed++;
      onProgress?.call(
        completed: completed,
        total: wouldFillIds.length,
        buildId: id,
        outcome: BulkFillInOutcome.wouldFill,
        detail: 'filled completely (${planned.row.slotsFilled.length} slots)',
      );
      if (yieldBetweenBuilds != null) {
        await yieldBetweenBuilds();
      } else {
        await Future<void>.delayed(Duration.zero);
      }
    }

    return BulkFillInApplySummary(
      filled: filled,
      cancelled: cancelled,
      appliedBuildIds: List<String>.unmodifiable(appliedIds),
      scopeBuildIds: List<String>.unmodifiable(scopeIds),
    );
  }

  /// Restore pre-bulk snapshot (builds + missing_by_build.json).
  Future<void> undo({
    required void Function(MockBuild restored) onBuildRestored,
  }) async {
    final blobs = await undoSnapshot.restore();
    for (final entry in blobs.entries) {
      onBuildRestored(decodeMockBuildSnapshot(entry.value));
    }
  }
}

/// Summary after Confirm apply (possibly cancelled mid-pass).
class BulkFillInApplySummary {
  const BulkFillInApplySummary({
    required this.filled,
    required this.cancelled,
    required this.appliedBuildIds,
    required this.scopeBuildIds,
  });

  final int filled;
  final bool cancelled;
  final List<String> appliedBuildIds;

  /// Frozen scope (for negative asserts that out-of-scope ids are untouched).
  final List<String> scopeBuildIds;
}

/// Encode a [MockBuild] to stable UTF-8 JSON bytes for bulk undo snapshots.
Uint8List encodeMockBuildSnapshot(MockBuild build) {
  final map = <String, dynamic>{
    'id': build.id,
    'name': build.name,
    'subclass': build.subclass,
    'exoticArmor': build.exoticArmor,
    'exoticWeapon': build.exoticWeapon,
    'slots': [
      for (final s in build.slots)
        <String, dynamic>{
          'slot': s.slot,
          'setId': s.setId,
          'pieceName': s.pieceName,
          'heldCopies': s.heldCopies,
          'isExoticSlot': s.isExoticSlot,
          if (s.statTotal != null) 'statTotal': s.statTotal,
          'filledIn': s.filledIn,
          'isSubstitute': s.isSubstitute,
        },
    ],
    'loop': build.loop,
    'artifact': <String, dynamic>{
      'name': build.artifact.name,
      'season': build.artifact.season,
      'perks': List<String>.from(build.artifact.perks),
    },
    'setBonuses': [
      for (final b in build.setBonuses)
        <String, dynamic>{
          'setId': b.setId,
          'setName': b.setName,
          'pieces': b.pieces,
          'tier': b.tier,
          'text': b.text,
        },
    ],
    'stats': [
      for (final s in build.stats)
        <String, dynamic>{
          'id': s.id.name,
          'value': s.value,
        },
    ],
    if (build.splitWhy != null) 'splitWhy': build.splitWhy,
    if (build.creator != null) 'creator': build.creator,
    if (build.dimLink != null) 'dimLink': build.dimLink,
    if (build.exoticWeaponType != null)
      'exoticWeaponType': build.exoticWeaponType,
    if (build.exoticWeaponDamageType != null)
      'exoticWeaponDamageType': build.exoticWeaponDamageType,
    if (build.exoticWeaponSlot != null)
      'exoticWeaponSlot': build.exoticWeaponSlot,
    if (build.armorSetProposal != null)
      'armorSetProposal': build.armorSetProposal,
    if (build.setBonusUnresolvedNote != null)
      'setBonusUnresolvedNote': build.setBonusUnresolvedNote,
    'isOptimized': build.isOptimized,
  };
  return Uint8List.fromList(utf8.encode(jsonEncode(map)));
}

/// Decode bytes produced by [encodeMockBuildSnapshot].
MockBuild decodeMockBuildSnapshot(Uint8List bytes) {
  final map = jsonDecode(utf8.decode(bytes)) as Map<String, dynamic>;
  return MockBuild(
    id: map['id'] as String? ?? '',
    name: map['name'] as String? ?? '',
    subclass: map['subclass'] as String? ?? '',
    exoticArmor: map['exoticArmor'] as String? ?? '',
    exoticWeapon: map['exoticWeapon'] as String? ?? '',
    slots: [
      for (final raw in (map['slots'] as List? ?? const []))
        if (raw is Map)
          MockSlotAssignment(
            slot: raw['slot'] as String? ?? '',
            setId: raw['setId'] as String? ?? '',
            pieceName: raw['pieceName'] as String? ?? '',
            heldCopies: raw['heldCopies'] as int? ?? 1,
            isExoticSlot: raw['isExoticSlot'] as bool? ?? false,
            statTotal: raw['statTotal'] as int?,
            filledIn: raw['filledIn'] as bool? ?? false,
            isSubstitute: raw['isSubstitute'] as bool? ?? false,
          ),
    ],
    loop: map['loop'] as String? ?? '',
    artifact: () {
      final a = map['artifact'];
      if (a is Map) {
        return MockArtifact(
          name: a['name'] as String? ?? '',
          season: a['season'] as String? ?? '',
          perks: [
            for (final p in (a['perks'] as List? ?? const []))
              if (p is String) p,
          ],
        );
      }
      return const MockArtifact(name: '', season: '');
    }(),
    setBonuses: [
      for (final raw in (map['setBonuses'] as List? ?? const []))
        if (raw is Map)
          MockSetBonus(
            setId: raw['setId'] as String? ?? '',
            setName: raw['setName'] as String? ?? '',
            pieces: raw['pieces'] as int? ?? 0,
            tier: raw['tier'] as String? ?? '',
            text: raw['text'] as String? ?? '',
          ),
    ],
    stats: [
      for (final raw in (map['stats'] as List? ?? const []))
        if (raw is Map)
          MockStatTotal(
            id: _statIdFromName(raw['id'] as String? ?? ''),
            value: raw['value'] as int? ?? 0,
          ),
    ],
    splitWhy: map['splitWhy'] as String?,
    creator: map['creator'] as String?,
    dimLink: map['dimLink'] as String?,
    exoticWeaponType: map['exoticWeaponType'] as String?,
    exoticWeaponDamageType: map['exoticWeaponDamageType'] as String?,
    exoticWeaponSlot: map['exoticWeaponSlot'] as String?,
    armorSetProposal: map['armorSetProposal'] as String?,
    setBonusUnresolvedNote: map['setBonusUnresolvedNote'] as String?,
    isOptimized: map['isOptimized'] as bool? ?? false,
  );
}

MockStatId _statIdFromName(String name) {
  for (final id in MockStatId.values) {
    if (id.name == name) return id;
  }
  return MockStatId.health;
}
