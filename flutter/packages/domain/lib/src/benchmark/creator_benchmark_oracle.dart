/// Exhaustive bounded oracle + graded scoring (DBD-35).
/// graded = hardGate * (0.65*closeness + 0.35*rankComponent).
library;

import '../evaluators/optimizer_constraints.dart';
import '../evaluators/optimizer_enumerate.dart';
import '../evaluators/optimizer_pipeline.dart';
import '../evaluators/optimizer_ranking.dart';
import '../evaluators/optimizer_score.dart';
import '../models/equipment.dart';
import '../models/optimizer.dart';
import '../models/soft_stats.dart';
import 'creator_benchmark_identity.dart';
import 'creator_benchmark_types.dart';

/// Mean graded-score floor (synthetic baseline mean 1.0; floor 0.95).
const double kCreatorBenchmarkMeanScoreFloor = 0.95;

/// Max Cartesian kits for an exact oracle before [oracle_skipped].
const int kCreatorBenchmarkOracleCap = 40000;

/// Weight on objective closeness inside the graded score.
const double kCreatorBenchmarkClosenessWeight = 0.65;

/// Weight on oracle-best rank component inside the graded score.
const double kCreatorBenchmarkRankWeight = 0.35;

/// Canonical kit identity: sorted instance IDs joined by `|`.
String creatorBenchmarkKitKey(Iterable<String> instanceIds) {
  final ids = instanceIds.toList()..sort();
  return ids.join('|');
}

String creatorBenchmarkComboKey(ArmorCombination combo) =>
    creatorBenchmarkKitKey(combo.pieces.map((p) => p.instanceId));

int creatorBenchmarkObjective(
  Map<ArmorStatName, int> stats,
  List<ArmorStatName> priorities,
) {
  if (priorities.isEmpty) return sumAllStats(stats);
  return sumPrioritizedStats(stats, priorities);
}

KitConstraints constraintsForCreatorTarget(
  CreatorBenchmarkTarget target, {
  ExoticIdentityIndex? exoticIdentity,
}) {
  final primary = target.exoticArmorHash;
  final equivalents = primary == null
      ? null
      : (exoticIdentity?.equivalents(primary) ?? {primary});
  return KitConstraints(
    lockedExoticItemHash: primary,
    lockedExoticEquivalentHashes: equivalents,
    setBonusGoals: target.setGoals,
  );
}

bool comboMeetsHardConstraints(
  ArmorCombination combo,
  CreatorBenchmarkTarget target, {
  ExoticIdentityIndex? exoticIdentity,
}) {
  if (target.hasExotic) {
    final want = target.exoticArmorHash!;
    final ok = combo.pieces.any((p) {
      if (exoticIdentity != null) {
        return exoticIdentity.sameExotic(p.itemHash, want);
      }
      return p.itemHash == want;
    });
    if (!ok) return false;
  }
  final asCandidates = [
    for (final p in combo.pieces)
      CandidatePiece(
        slot: p.slot,
        itemHash: p.itemHash,
        instanceId: p.instanceId,
        isExotic: p.isExotic,
        setBonusKey: p.setBonusKey,
        statValues: p.statValues,
      ),
  ];
  if (!satisfiesSetBonusGoals(asCandidates, target.setGoals)) return false;
  if (target.hasStatConstraints &&
      !meetsSoftThresholds(combo.estimatedStats, target.statConstraints)) {
    return false;
  }
  return true;
}

/// Exhaustive oracle (no prune). Null when over cap → oracle_skipped.
List<ArmorCombination>? oracleRankKits({
  required List<CandidatePiece> candidates,
  required CreatorBenchmarkTarget target,
  int cap = kCreatorBenchmarkOracleCap,
  ExoticIdentityIndex? exoticIdentity,
}) {
  final bySlot = groupBySlot(candidates);
  var product = 1;
  for (final slot in armorOptimizerSlots) {
    final n = bySlot[slot]?.length ?? 0;
    if (n == 0) return const [];
    product *= n;
    if (product > cap) return null;
  }
  final result = enumerateKits(
    bySlot,
    EnumerateOptions(
      constraints: constraintsForCreatorTarget(
        target,
        exoticIdentity: exoticIdentity,
      ),
      maxCombinations: cap,
    ),
  );
  if (result.truncated) return null;
  var combos = [for (final kit in result.kits) buildCombination(kit)];
  if (target.hasStatConstraints) {
    combos = [
      for (final c in combos)
        if (meetsSoftThresholds(c.estimatedStats, target.statConstraints)) c,
    ];
  }
  combos.sort(
    (a, b) => compareCombinations(
      a.asRankable,
      b.asRankable,
      target.statPriorities.isEmpty ? null : target.statPriorities,
      false,
    ),
  );
  return combos;
}

/// Score one build vs exhaustive oracle ground truth.
CreatorBenchmarkBuildScore scoreCreatorBuildGraded({
  required CreatorBenchmarkTarget target,
  required ArmorOptimizeResponse response,
  required List<CandidatePiece> pool,
  required List<ArmorCombination>? oracleRanked,
  int maxResults = 25,
  ExoticIdentityIndex? exoticIdentity,
}) {
  final notes = <String>[];
  final oracleSatisfiable =
      oracleRanked != null && oracleRanked.isNotEmpty;
  if (oracleRanked == null) {
    notes.add('oracle_skipped');
  }

  String oracleBestKey = '';
  var oracleObjective = 0;
  if (oracleSatisfiable) {
    oracleBestKey = creatorBenchmarkComboKey(oracleRanked.first);
    oracleObjective = creatorBenchmarkObjective(
      oracleRanked.first.estimatedStats,
      target.statPriorities,
    );
  }

  if (response.combinations.isEmpty) {
    return CreatorBenchmarkBuildScore(
      dimId: target.dimId,
      name: target.name,
      season: target.season,
      exoticMet: target.hasExotic ? false : null,
      setBonusMet: false,
      statConstraintsMet: target.hasStatConstraints ? false : null,
      hardGate: 0,
      closeness: 0,
      rankComponent: 0,
      gradedScore: 0,
      top1EqualsOracle: false,
      oracleRank: null,
      oracleBestKey: oracleBestKey,
      optimizerTopKey: null,
      oracleObjective: oracleObjective,
      optimizerObjective: null,
      oracleSatisfiable: oracleSatisfiable,
      poolSize: pool.length,
      emptyReasonCode: response.emptyReason?.code.wireName,
      notes: notes,
    );
  }

  final top = response.combinations.first;
  final topKey = creatorBenchmarkComboKey(top);
  final exoticMet = target.hasExotic
      ? top.pieces.any((p) {
          final want = target.exoticArmorHash!;
          if (exoticIdentity != null) {
            return exoticIdentity.sameExotic(p.itemHash, want);
          }
          return p.itemHash == want;
        })
      : null;
  final setMet = satisfiesSetBonusGoals(
    [
      for (final p in top.pieces)
        CandidatePiece(
          slot: p.slot,
          itemHash: p.itemHash,
          instanceId: p.instanceId,
          isExotic: p.isExotic,
          setBonusKey: p.setBonusKey,
          statValues: p.statValues,
        ),
    ],
    target.setGoals,
  );
  final consMet = target.hasStatConstraints
      ? meetsSoftThresholds(top.estimatedStats, target.statConstraints)
      : null;
  final hardOk = comboMeetsHardConstraints(
    top,
    target,
    exoticIdentity: exoticIdentity,
  );
  final hardGate = hardOk ? 1.0 : 0.0;

  final optObj = creatorBenchmarkObjective(
    top.estimatedStats,
    target.statPriorities,
  );
  double closeness = 0;
  if (oracleSatisfiable && oracleObjective > 0) {
    closeness = (optObj / oracleObjective).clamp(0.0, 1.0);
  } else if (oracleSatisfiable && oracleObjective == 0 && optObj == 0) {
    closeness = 1.0;
  }

  int? oracleRank;
  if (oracleSatisfiable) {
    for (var i = 0; i < response.combinations.length; i++) {
      if (creatorBenchmarkComboKey(response.combinations[i]) == oracleBestKey) {
        oracleRank = i + 1;
        break;
      }
    }
  }
  final rankComponent = oracleRank == null
      ? 0.0
      : (maxResults - oracleRank + 1) / maxResults;

  final graded = hardGate *
      (kCreatorBenchmarkClosenessWeight * closeness +
          kCreatorBenchmarkRankWeight * rankComponent);

  final top1Equals = oracleSatisfiable && topKey == oracleBestKey;
  if (!top1Equals && oracleSatisfiable && hardOk) {
    notes.add(
      'top1≠oracle obj=$optObj oracleObj=$oracleObjective rank=$oracleRank',
    );
  }

  return CreatorBenchmarkBuildScore(
    dimId: target.dimId,
    name: target.name,
    season: target.season,
    exoticMet: exoticMet,
    setBonusMet: setMet,
    statConstraintsMet: consMet,
    hardGate: hardGate,
    closeness: closeness,
    rankComponent: rankComponent,
    gradedScore: graded,
    top1EqualsOracle: top1Equals,
    oracleRank: oracleRank,
    oracleBestKey: oracleBestKey,
    optimizerTopKey: topKey,
    oracleObjective: oracleObjective,
    optimizerObjective: optObj,
    oracleSatisfiable: oracleSatisfiable,
    poolSize: pool.length,
    emptyReasonCode: response.emptyReason?.code.wireName,
    notes: notes,
  );
}
