/// Aggregate-only analysis helpers for optional real DIM inventory runs.
///
/// Never logs instance ids or item names from the CSV — only build ids/names
/// from creator_targets and catalog exotic/set labels already in the snapshot.
/// Per-build [BuildGapReport.toJson] also omits instance ids.
library;

import '../evaluators/build_gap_report.dart';
import '../models/equipment.dart';
import '../models/optimizer.dart';
import 'creator_benchmark.dart';
import 'creator_benchmark_types.dart';

/// Why a creator target cannot be satisfied from the provided inventory.
enum CreatorUnsatisfiableReason {
  missingExotic,
  notEnoughSetPieces,
  statConstraintsUnreachable,
  oracleSkipped,
}

class CreatorRealInventoryBuildResult {
  const CreatorRealInventoryBuildResult({
    required this.score,
    required this.satisfiable,
    this.unsatReason,
  });

  final CreatorBenchmarkBuildScore score;
  final bool satisfiable;
  final CreatorUnsatisfiableReason? unsatReason;
}

/// Classify hard-constraint ownership before scoring.
CreatorUnsatisfiableReason? classifyUnsatisfiable({
  required CreatorBenchmarkTarget target,
  required List<CandidatePiece> fullPool,
  ExoticIdentityIndex? exoticIdentity,
}) {
  if (target.hasExotic) {
    final want = target.exoticArmorHash!;
    final has = fullPool.any((p) {
      if (!p.isExotic) return false;
      if (exoticIdentity != null) {
        return exoticIdentity.sameExotic(p.itemHash, want);
      }
      return p.itemHash == want;
    });
    if (!has) return CreatorUnsatisfiableReason.missingExotic;
  }
  if (unmetSetGoals(target: target, fullPool: fullPool).isNotEmpty) {
    return CreatorUnsatisfiableReason.notEnoughSetPieces;
  }
  return null;
}

/// Set goals the inventory cannot cover (distinct slots with that family).
List<SetBonusCoverageGoal> unmetSetGoals({
  required CreatorBenchmarkTarget target,
  required List<CandidatePiece> fullPool,
}) {
  final unmet = <SetBonusCoverageGoal>[];
  for (final goal in target.setGoals) {
    final want = goal.setBonusKey.trim().toLowerCase();
    final bySlot = <EquipmentSlot>{};
    for (final p in fullPool) {
      if (p.isExotic) continue;
      final key = p.setBonusKey?.trim().toLowerCase();
      if (key == want) bySlot.add(p.slot);
    }
    if (bySlot.length < goal.minPieces) unmet.add(goal);
  }
  return unmet;
}

/// Run graded benchmark + ownership classification (aggregates only).
Map<String, Object?> analyzeRealInventory({
  required List<CreatorBenchmarkTarget> targets,
  required List<CandidatePiece> inventory,
  int maxResults = 25,
  ExoticIdentityIndex? exoticIdentity,
}) {
  final report = runCreatorBenchmark(
    targets: targets,
    inventoryCandidates: inventory,
    includeSynergyColumn: false,
    maxResults: maxResults,
    exoticIdentity: exoticIdentity,
  );

  final missingExotic = <String, int>{}; // exoticArmorName → count
  final missingSet = <String, int>{}; // setBonusKey → count
  var unsatConstraints = 0;
  var unsatExotic = 0;
  var unsatSet = 0;
  var skipped = 0;

  final satScores = <CreatorBenchmarkBuildScore>[];
  final bugs = <Map<String, Object?>>[];
  final perBuildGaps = <Map<String, Object?>>[];

  for (var i = 0; i < targets.length; i++) {
    final t = targets[i];
    final s = report.scores[i];
    final gapReport = analyzeBuildGaps(
      BuildGapAnalysisInput(
        candidates: inventory,
        constraints: constraintsForCreatorTarget(
          t,
          exoticIdentity: exoticIdentity,
        ),
        lockedExoticName: t.exoticArmorName,
        statTargets: t.hasStatConstraints ? t.statConstraints : null,
        requireThresholds: t.hasStatConstraints,
        statPriorities: t.statPriorities,
        maxResults: maxResults,
        classType: GuardianClass.warlock.wireName,
      ),
    );
    if (gapReport.hasGaps) {
      perBuildGaps.add({
        'dimId': t.dimId,
        'name': t.name,
        'gapReport': gapReport.toJson(),
      });
    }
    final pre = classifyUnsatisfiable(
      target: t,
      fullPool: inventory,
      exoticIdentity: exoticIdentity,
    );
    if (pre == CreatorUnsatisfiableReason.missingExotic) {
      unsatExotic += 1;
      final label = t.exoticArmorName ?? 'hash:${t.exoticArmorHash}';
      missingExotic[label] = (missingExotic[label] ?? 0) + 1;
      continue;
    }
    if (pre == CreatorUnsatisfiableReason.notEnoughSetPieces) {
      unsatSet += 1;
      for (final g in unmetSetGoals(target: t, fullPool: inventory)) {
        missingSet[g.setBonusKey] = (missingSet[g.setBonusKey] ?? 0) + 1;
      }
      continue;
    }
    if (s.notes.contains('oracle_skipped')) {
      skipped += 1;
      continue;
    }
    if (!s.oracleSatisfiable) {
      unsatConstraints += 1;
      continue;
    }
    satScores.add(s);
    final gap = s.oracleObjective - (s.optimizerObjective ?? 0);
    // Only flag when top-1 misses and objective is strictly worse.
    if (s.isLikelyBug && gap > 0) {
      bugs.add({
        'name': t.name,
        'dimId': t.dimId,
        'gradedScore': s.gradedScore,
        'scoreGap': gap,
      });
    }
  }

  List<MapEntry<String, int>> topN(Map<String, int> m, int n) {
    final e = m.entries.toList()
      ..sort((a, b) {
        final byCount = b.value.compareTo(a.value);
        if (byCount != 0) return byCount;
        return a.key.compareTo(b.key);
      });
    return e.take(n).toList();
  }

  final graded = [for (final s in satScores) s.gradedScore]..sort();
  double mean(List<double> xs) =>
      xs.isEmpty ? 0 : xs.reduce((a, b) => a + b) / xs.length;
  double pct(List<double> xs, double p) {
    if (xs.isEmpty) return 0;
    return xs[((xs.length - 1) * p).floor()];
  }

  final ranks = [
    for (final s in satScores)
      if (s.oracleRank != null) s.oracleRank!.toDouble(),
  ];
  final worst = List<CreatorBenchmarkBuildScore>.from(satScores)
    ..sort((a, b) => a.gradedScore.compareTo(b.gradedScore));

  return {
    'buildsRun': targets.length,
    'warlockCandidates': inventory.length,
    'oracleSkipped': skipped,
    'hardConstraintSatisfiable': satScores.length,
    'unsatisfiable': {
      'missingExotic': unsatExotic,
      'notEnoughSetPieces': unsatSet,
      'statConstraintsUnreachable': unsatConstraints,
    },
    'partitionSum':
        skipped + satScores.length + unsatExotic + unsatSet + unsatConstraints,
    'topMissingExotics': [
      for (final e in topN(missingExotic, 10)) {'name': e.key, 'count': e.value},
    ],
    'topMissingSets': [
      for (final e in topN(missingSet, 10)) {'name': e.key, 'count': e.value},
    ],
    'amongSatisfiable': {
      'count': satScores.length,
      'top1EqualsOracleShare': satScores.isEmpty
          ? 0
          : satScores.where((s) => s.top1EqualsOracle).length / satScores.length,
      'meanScore': mean(graded),
      'medianScore': pct(graded, 0.5),
      'p10Score': pct(graded, 0.1),
      'meanOracleRank': ranks.isEmpty ? null : mean(ranks),
      'worst10': [
        for (final w in worst.take(10))
          {
            'name': w.name,
            'dimId': w.dimId,
            'gradedScore': w.gradedScore,
          },
      ],
    },
    'bugs': bugs,
    'perBuildGapReports': perBuildGaps,
    'gapReportCount': perBuildGaps.length,
    'formula': report.toJson()['formula'],
  };
}
