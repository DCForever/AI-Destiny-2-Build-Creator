/// Pure creator-loadout optimizer benchmark runner (DBD-35).
library;

import '../evaluators/optimizer_pipeline.dart';
import '../evaluators/optimizer_synergy.dart';
import '../fill_in/candidates_from_dim_armor.dart';
import '../fill_in/fill_in_inventory.dart';
import '../models/equipment.dart';
import '../models/optimizer.dart';
import '../models/soft_stats.dart';
import 'creator_benchmark_identity.dart';
import 'creator_benchmark_oracle.dart';
import 'creator_benchmark_pool.dart';
import 'creator_benchmark_types.dart';

export 'creator_benchmark_comparison.dart';
export 'creator_benchmark_identity.dart';
export 'creator_benchmark_oracle.dart';
export 'creator_benchmark_parse.dart';
export 'creator_benchmark_report.dart';

bool _isTargetExotic(
  CandidatePiece p,
  CreatorBenchmarkTarget target, {
  ExoticIdentityIndex? exoticIdentity,
}) {
  final want = target.exoticArmorHash;
  if (want == null || !p.isExotic) return false;
  if (exoticIdentity != null) return exoticIdentity.sameExotic(p.itemHash, want);
  return p.itemHash == want;
}

/// Shrink real inventory for an exact bounded oracle (oversize → skipped).
List<CandidatePiece> filterPoolForBoundedOracle({
  required List<CandidatePiece> pool,
  required CreatorBenchmarkTarget target,
  ExoticIdentityIndex? exoticIdentity,
}) {
  final neededSets = {
    for (final g in target.setGoals) g.setBonusKey.trim().toLowerCase(),
  };
  final primary =
      target.statPriorities.isEmpty ? null : target.statPriorities.first;
  final lockedHashes = target.exoticArmorHash == null
      ? const <int>{}
      : (exoticIdentity?.equivalents(target.exoticArmorHash!) ??
          {target.exoticArmorHash!});

  final kept = <CandidatePiece>[];
  final fillersBySlot = <EquipmentSlot, List<CandidatePiece>>{
    for (final s in EquipmentSlot.armorSlots) s: <CandidatePiece>[],
  };

  for (final p in pool) {
    if (target.exoticArmorHash != null &&
        p.isExotic &&
        !lockedHashes.contains(p.itemHash)) {
      continue;
    }
    if (target.exoticArmorHash != null &&
        target.exoticSlot != null &&
        p.slot == target.exoticSlot &&
        p.isExotic &&
        !lockedHashes.contains(p.itemHash)) {
      continue;
    }

    final key = p.setBonusKey?.trim().toLowerCase();
    final contributes =
        !p.isExotic && key != null && neededSets.contains(key);
    final isLockedExotic = _isTargetExotic(
      p,
      target,
      exoticIdentity: exoticIdentity,
    );

    if (isLockedExotic || contributes) {
      kept.add(p);
      continue;
    }
    if (p.isExotic) continue;
    fillersBySlot[p.slot]?.add(p);
  }

  const fillerCap = 4;
  for (final slot in EquipmentSlot.armorSlots) {
    final fillers = fillersBySlot[slot]!;
    if (primary != null) {
      fillers.sort(
        (a, b) => (b.statValues[primary] ?? 0)
            .compareTo(a.statValues[primary] ?? 0),
      );
    }
    kept.addAll(fillers.take(fillerCap));
  }
  return kept;
}

List<ArmorStatName> _prioritiesForMode(
  CreatorBenchmarkTarget target, {
  required bool weakenReversed,
}) {
  if (!weakenReversed || target.statPriorities.isEmpty) {
    return target.statPriorities;
  }
  return target.statPriorities.reversed.toList();
}

/// Run the offline graded benchmark.
///
/// [inventoryCandidates] when non-null uses that shared Warlock pool (real DIM
/// CSV path). Otherwise each target gets a synthetic near-miss pool.
/// [weakenReversedPriorities] is test-only: ranks with reversed priorities.
CreatorBenchmarkReport runCreatorBenchmark({
  required List<CreatorBenchmarkTarget> targets,
  ArmorOptimizeRankingMode rankingMode = ArmorOptimizeRankingMode.standard,
  double baselineFloor = kCreatorBenchmarkMeanScoreFloor,
  int maxResults = 25,
  List<CandidatePiece>? inventoryCandidates,
  bool weakenReversedPriorities = false,
  bool includeSynergyColumn = true,
  ExoticIdentityIndex? exoticIdentity,
  Map<String, SynergyRankingContext>? synergyByTarget,
}) {
  final scores = <CreatorBenchmarkBuildScore>[];
  var oracleSkipped = 0;

  for (final target in targets) {
    // Synthetic: near-miss pool. Real inventory: same hard-constraint slice
    // for optimize + oracle so top-1 comparisons stay exact under the cap.
    final pool = inventoryCandidates != null
        ? filterPoolForBoundedOracle(
            pool: inventoryCandidates,
            target: target,
            exoticIdentity: exoticIdentity,
          )
        : syntheticPoolForCreatorTarget(target);

    // Weakened mode only corrupts optimizer ranking; oracle keeps true intent.
    final optPriorities = _prioritiesForMode(
      target,
      weakenReversed: weakenReversedPriorities,
    );
    final thresholds =
        target.hasStatConstraints ? target.statConstraints : null;

    SynergyRankingContext? synergy;
    if (rankingMode == ArmorOptimizeRankingMode.synergy) {
      synergy = synergyByTarget == null
          ? null
          : synergyByTarget[target.dimId];
    }

    final response = optimizeArmorCore(
      ArmorOptimizeRequest(
        candidates: pool,
        constraints: constraintsForCreatorTarget(
          target,
          exoticIdentity: exoticIdentity,
        ),
        statPriorities: optPriorities,
        statThresholds: thresholds,
        requireThresholds: target.hasStatConstraints,
        rankingMode: rankingMode,
        synergyTagWeights: synergy?.tagWeights ?? const {},
        synergyItemTagsByHash: synergy?.itemTagsByHash ?? const {},
        maxResults: maxResults,
        classType: GuardianClass.warlock.wireName,
      ),
    );

    final oracle = oracleRankKits(
      candidates: pool,
      target: target,
      exoticIdentity: exoticIdentity,
    );
    if (oracle == null) oracleSkipped += 1;

    scores.add(
      scoreCreatorBuildGraded(
        target: target,
        response: response,
        pool: pool,
        oracleRanked: oracle,
        maxResults: maxResults,
        exoticIdentity: exoticIdentity,
      ),
    );
  }

  double? synergyMean;
  if (includeSynergyColumn &&
      rankingMode == ArmorOptimizeRankingMode.standard &&
      !weakenReversedPriorities &&
      inventoryCandidates == null) {
    // PR C: run synergy column for the same targets (empty context → = off).
    final synergyReport = runCreatorBenchmark(
      targets: targets,
      rankingMode: ArmorOptimizeRankingMode.synergy,
      baselineFloor: baselineFloor,
      maxResults: maxResults,
      includeSynergyColumn: false,
      synergyByTarget: synergyByTarget,
      exoticIdentity: exoticIdentity,
    );
    synergyMean = synergyReport.meanScore;
  }

  return _aggregate(
    rankingMode: rankingMode,
    baselineFloor: baselineFloor,
    scores: scores,
    synergyMeanScore: synergyMean,
    oracleSkipped: oracleSkipped,
  );
}

double _mean(Iterable<double> xs) {
  final list = xs.toList();
  if (list.isEmpty) return 0;
  return list.reduce((a, b) => a + b) / list.length;
}

double _percentile(List<double> sortedAsc, double p) {
  if (sortedAsc.isEmpty) return 0;
  final idx = ((sortedAsc.length - 1) * p).floor();
  return sortedAsc[idx.clamp(0, sortedAsc.length - 1)];
}

CreatorBenchmarkReport _aggregate({
  required ArmorOptimizeRankingMode rankingMode,
  required double baselineFloor,
  required List<CreatorBenchmarkBuildScore> scores,
  double? synergyMeanScore,
  int oracleSkipped = 0,
}) {
  final graded = [for (final s in scores) s.gradedScore]..sort();
  final mean = _mean(graded);
  final median = _percentile(graded, 0.5);
  final p10 = _percentile(graded, 0.1);
  final scored = [
    for (final s in scores)
      if (!s.notes.contains('oracle_skipped')) s,
  ];
  final top1 = scored.where((s) => s.top1EqualsOracle).length;
  final ranks = [
    for (final s in scored)
      if (s.oracleRank != null) s.oracleRank!.toDouble(),
  ];
  final worst = List<CreatorBenchmarkBuildScore>.from(scored)
    ..sort((a, b) => a.gradedScore.compareTo(b.gradedScore));
  final worst20 = worst.take(20).toList();
  final bugs = scores.where((s) => s.isLikelyBug).toList();
  final alwaysSat =
      scored.isNotEmpty && scored.every((s) => s.oracleSatisfiable);

  return CreatorBenchmarkReport(
    rankingMode: rankingMode,
    baselineFloor: baselineFloor,
    total: scores.length,
    meanScore: mean,
    medianScore: median,
    p10Score: p10,
    top1MatchRate: scored.isEmpty ? 0.0 : top1 / scored.length,
    meanOracleRank: ranks.isEmpty ? null : _mean(ranks),
    oracleAlwaysSatisfiable: alwaysSat && oracleSkipped == 0,
    oracleSkipped: oracleSkipped,
    scores: scores,
    worst: worst20,
    bugs: bugs,
    synergyMeanScore: synergyMeanScore,
  );
}

/// Map Fill-In DIM armor rows → optimizer candidates with set keys.
List<CandidatePiece> warlockCandidatesFromDimInventory({
  required List<FillInInventoryItem> items,
  required Map<int, String> setBonusKeyByItemHash,
}) {
  return candidatesFromDimArmorItems(
    items: items,
    guardianClass: GuardianClass.warlock,
    setBonusKeyByItemHash: setBonusKeyByItemHash,
  );
}
