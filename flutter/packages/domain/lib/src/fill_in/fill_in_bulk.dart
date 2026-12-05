import '../models/equipment.dart';
import 'fill_in_result.dart';
import 'fill_in_substitute.dart';

/// Dry-run / apply outcome for one build in a Bulk Fill In pass.
enum BulkFillInOutcome {
  /// Every required slot is already held — nothing to write.
  alreadyFilled,

  /// Every empty slot has a planned substitute (complete fill).
  wouldFill,

  /// At least one empty slot remains after planning — skip whole build.
  skipped,
}

/// One row in a Bulk Fill In dry-run report.
class BulkFillInRow {
  const BulkFillInRow({
    required this.buildId,
    required this.name,
    required this.outcome,
    required this.slotsFilled,
    this.reason,
  });

  final String buildId;
  final String name;
  final BulkFillInOutcome outcome;

  /// Slots that would receive a substitute (empty → planned fill).
  final List<EquipmentSlot> slotsFilled;

  /// Human reason when [outcome] is [BulkFillInOutcome.skipped] (or notes).
  final String? reason;
}

/// Aggregate dry-run report for a frozen build-id scope.
class BulkFillInDryRunReport {
  const BulkFillInDryRunReport({
    required this.scopeTotal,
    required this.wouldFill,
    required this.skipped,
    required this.alreadyFilled,
    required this.filtered,
    required this.rows,
  });

  /// Frozen id count (not the full library when filtered).
  final int scopeTotal;
  final int wouldFill;
  final int skipped;
  final int alreadyFilled;
  final bool filtered;
  final List<BulkFillInRow> rows;
}

/// Classify one build after [matchFillIn] + [planFillInSubstitutes].
///
/// Complete-fill only: any remaining empty slot (no substitute) → skipped.
/// All slots already held → alreadyFilled. Otherwise wouldFill.
///
/// Does not mutate inventory. Does not invent matcher rules.
BulkFillInRow classifyBulkFillInBuild({
  required String buildId,
  required String name,
  required FillInBuildResult match,
  required List<FillInSlotDiff> diffs,
}) {
  final diffBySlot = <EquipmentSlot, FillInSlotDiff>{
    for (final d in diffs) d.slot: d,
  };

  final emptySlots = <EquipmentSlot>[
    for (final slot in match.slots)
      if (!slot.isHeld) slot.slot,
  ];

  if (emptySlots.isEmpty) {
    return BulkFillInRow(
      buildId: buildId,
      name: name,
      outcome: BulkFillInOutcome.alreadyFilled,
      slotsFilled: const [],
      reason: 'No empty slots — nothing to write',
    );
  }

  final uncovered = <EquipmentSlot>[];
  final filled = <EquipmentSlot>[];
  for (final slot in emptySlots) {
    final diff = diffBySlot[slot];
    if (diff != null && diff.wouldSubstitute) {
      filled.add(slot);
    } else {
      uncovered.add(slot);
    }
  }

  if (uncovered.isNotEmpty) {
    final labels = [
      for (final s in uncovered) s.wireName,
    ].join(', ');
    return BulkFillInRow(
      buildId: buildId,
      name: name,
      outcome: BulkFillInOutcome.skipped,
      slotsFilled: List<EquipmentSlot>.unmodifiable(filled),
      reason:
          'Incomplete — empty slots would remain ($labels); skip whole build',
    );
  }

  return BulkFillInRow(
    buildId: buildId,
    name: name,
    outcome: BulkFillInOutcome.wouldFill,
    slotsFilled: List<EquipmentSlot>.unmodifiable(filled),
    reason: 'Complete fill planned; pins preserved',
  );
}

/// Aggregate classified rows into a dry-run report for the frozen scope.
///
/// [buildIds] is the frozen order; only those ids appear. Rows for missing
/// classifications are omitted — callers must classify every in-scope id.
BulkFillInDryRunReport assembleBulkFillInReport({
  required List<String> buildIds,
  required Map<String, BulkFillInRow> rowsById,
  required bool filtered,
}) {
  final rows = <BulkFillInRow>[
    for (final id in buildIds)
      if (rowsById[id] != null) rowsById[id]!,
  ];
  var wouldFill = 0;
  var skipped = 0;
  var alreadyFilled = 0;
  for (final row in rows) {
    switch (row.outcome) {
      case BulkFillInOutcome.wouldFill:
        wouldFill++;
      case BulkFillInOutcome.skipped:
        skipped++;
      case BulkFillInOutcome.alreadyFilled:
        alreadyFilled++;
    }
  }
  return BulkFillInDryRunReport(
    scopeTotal: buildIds.length,
    wouldFill: wouldFill,
    skipped: skipped,
    alreadyFilled: alreadyFilled,
    filtered: filtered,
    rows: List<BulkFillInRow>.unmodifiable(rows),
  );
}

/// AppBar / dialog label for the frozen visible scope.
String bulkFillInActionLabel({
  required int visibleCount,
  required bool filtered,
}) {
  if (!filtered) return 'Fill In all builds';
  return 'Fill In $visibleCount filtered builds';
}

/// True when any Builds list search/filter is active (not the full library).
bool bulkFillInScopeIsFiltered({
  required String query,
  String? exoticArmor,
  String? exoticWeapon,
  String? subclass,
  String? setId,
  Object? readiness,
}) {
  if (query.trim().isNotEmpty) return true;
  if (exoticArmor != null && exoticArmor.trim().isNotEmpty) return true;
  if (exoticWeapon != null && exoticWeapon.trim().isNotEmpty) return true;
  if (subclass != null && subclass.trim().isNotEmpty) return true;
  if (setId != null && setId.trim().isNotEmpty) return true;
  if (readiness != null) return true;
  return false;
}
