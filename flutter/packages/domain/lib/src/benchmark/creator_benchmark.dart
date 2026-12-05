/// Pure creator-loadout optimizer benchmark runner (DBD-35).
library;

import '../evaluators/optimizer_constraints.dart';
import '../evaluators/optimizer_pipeline.dart';
import '../evaluators/optimizer_score.dart';
import '../models/equipment.dart';
import '../models/optimizer.dart';
import '../models/soft_stats.dart';
import 'creator_benchmark_pool.dart';
import 'creator_benchmark_types.dart';

export 'creator_benchmark_parse.dart';
export 'creator_benchmark_report.dart';

/// Measured baseline floor for the synthetic-pool standard ranking mode.
///
/// Measured baseline on the checked-in S27/S28 snapshot: **100%** (613/613)
/// under `ArmorOptimizeRankingMode.standard`. Floor is slightly below that so
/// a single intentional scoring tweak does not brick CI; regressions still fail.
const double kCreatorBenchmarkPassRateFloor = 0.98;

bool _comboMeetsSetGoals(
  ArmorCombination combo,
  List<SetBonusCoverageGoal> goals,
) {
  final pieces = [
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
  return satisfiesSetBonusGoals(pieces, goals);
}

bool _comboMeetsConstraints(
  ArmorCombination combo,
  Map<ArmorStatName, int> mins,
) {
  if (mins.isEmpty) return true;
  return meetsSoftThresholds(combo.estimatedStats, mins);
}

/// Score one optimizer response against a creator target.
CreatorBenchmarkBuildScore scoreCreatorBuild({
  required CreatorBenchmarkTarget target,
  required ArmorOptimizeResponse response,
  required List<CandidatePiece> pool,
}) {
  final notes = <String>[];
  if (response.combinations.isEmpty) {
    final code = response.emptyReason?.code.wireName;
    notes.add('empty combinations${code != null ? " ($code)" : ""}');
    return CreatorBenchmarkBuildScore(
      dimId: target.dimId,
      name: target.name,
      season: target.season,
      exoticMet: target.hasExotic ? false : null,
      setBonusMet: false,
      statConstraintsMet: target.hasStatConstraints ? false : null,
      topPriorityMet: target.statPriorities.isEmpty ? null : false,
      passed: false,
      emptyReasonCode: code,
      notes: notes,
    );
  }

  final top = response.combinations.first;
  final exoticMet = target.hasExotic
      ? top.pieces.any((p) => p.itemHash == target.exoticArmorHash)
      : null;
  final setMet = _comboMeetsSetGoals(top, target.setGoals);
  final consMet = target.hasStatConstraints
      ? _comboMeetsConstraints(top, target.statConstraints)
      : null;

  bool? topPriorityMet;
  if (target.statPriorities.isNotEmpty) {
    final pri = target.statPriorities.first;
    final topVal = top.estimatedStats[pri] ?? 0;
    var best = topVal;
    for (final c in response.combinations) {
      final v = c.estimatedStats[pri] ?? 0;
      if (v > best) best = v;
    }
    topPriorityMet = topVal >= best;
    if (topPriorityMet != true) {
      notes.add('top priority $pri: got $topVal bestReturned $best');
    }
  }

  if (exoticMet == false) notes.add('exotic hash not in top kit');
  if (!setMet) notes.add('set goals unmet in top kit');
  if (consMet == false) notes.add('statConstraints unmet in top kit');

  final passed = (exoticMet ?? true) &&
      setMet &&
      (consMet ?? true) &&
      (topPriorityMet ?? true);

  return CreatorBenchmarkBuildScore(
    dimId: target.dimId,
    name: target.name,
    season: target.season,
    exoticMet: exoticMet,
    setBonusMet: setMet,
    statConstraintsMet: consMet,
    topPriorityMet: topPriorityMet,
    passed: passed,
    emptyReasonCode: response.emptyReason?.code.wireName,
    notes: notes,
    satisfyingKitPresent: pool.isNotEmpty,
  );
}

/// Run the offline benchmark for [targets] under [rankingMode].
CreatorBenchmarkReport runCreatorBenchmark({
  required List<CreatorBenchmarkTarget> targets,
  ArmorOptimizeRankingMode rankingMode = ArmorOptimizeRankingMode.standard,
  double baselineFloor = kCreatorBenchmarkPassRateFloor,
  int maxResults = 25,
}) {
  final scores = <CreatorBenchmarkBuildScore>[];
  for (final target in targets) {
    final pool = syntheticPoolForCreatorTarget(target);
    final thresholds =
        target.hasStatConstraints ? target.statConstraints : null;
    final response = optimizeArmorCore(
      ArmorOptimizeRequest(
        candidates: pool,
        constraints: KitConstraints(
          lockedExoticItemHash: target.exoticArmorHash,
          setBonusGoals: target.setGoals,
        ),
        statPriorities: target.statPriorities,
        statThresholds: thresholds,
        requireThresholds: target.hasStatConstraints,
        rankingMode: rankingMode,
        maxResults: maxResults,
        classType: GuardianClass.warlock.wireName,
      ),
    );
    scores.add(
      scoreCreatorBuild(target: target, response: response, pool: pool),
    );
  }

  final total = scores.length;
  final passed = scores.where((s) => s.passed).length;
  final exoticApplicable = scores.where((s) => s.exoticMet != null).toList();
  final exoticOk = exoticApplicable.where((s) => s.exoticMet == true).length;
  final setOk = scores.where((s) => s.setBonusMet).length;
  final consApplicable =
      scores.where((s) => s.statConstraintsMet != null).toList();
  final consOk =
      consApplicable.where((s) => s.statConstraintsMet == true).length;
  final priApplicable = scores.where((s) => s.topPriorityMet != null).toList();
  final priOk = priApplicable.where((s) => s.topPriorityMet == true).length;

  double rate(int ok, int n) => n == 0 ? 1.0 : ok / n;

  return CreatorBenchmarkReport(
    rankingMode: rankingMode,
    baselineFloor: baselineFloor,
    total: total,
    passed: passed,
    exoticRate: rate(exoticOk, exoticApplicable.length),
    setBonusRate: rate(setOk, total),
    statConstraintsRate:
        consApplicable.isEmpty ? null : rate(consOk, consApplicable.length),
    topPriorityRate:
        priApplicable.isEmpty ? null : rate(priOk, priApplicable.length),
    passRate: rate(passed, total),
    scores: scores,
    failures: scores.where((s) => !s.passed).toList(),
    bugs: scores.where((s) => s.isLikelyBug).toList(),
  );
}
