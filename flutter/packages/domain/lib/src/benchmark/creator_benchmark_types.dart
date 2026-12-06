/// Creator-loadout optimizer benchmark DTOs (DBD-35).
///
/// Pure data only — snapshot JSON is parsed into these shapes; no IO.
library;

import '../models/equipment.dart';
import '../models/optimizer.dart';
import '../models/soft_stats.dart';

/// One legendary set piece referenced by a creator loadout.
class CreatorLegendaryPiece {
  const CreatorLegendaryPiece({
    required this.hash,
    required this.slot,
    required this.setBonusKey,
  });

  final int hash;
  final EquipmentSlot slot;
  final String setBonusKey;
}

/// One kept creator build from the checked-in snapshot.
class CreatorBenchmarkTarget {
  const CreatorBenchmarkTarget({
    required this.dimId,
    required this.name,
    required this.season,
    this.path,
    this.exoticArmorHash,
    this.exoticArmorName,
    this.exoticSlot,
    required this.setGoals,
    required this.legendarySetPieces,
    required this.statPriorities,
    required this.statModCounts,
    this.statConstraints = const {},
    this.artifactUnlocks = const [],
  });

  final String dimId;
  final String name;
  final String season;
  final String? path;
  final int? exoticArmorHash;
  final String? exoticArmorName;
  final EquipmentSlot? exoticSlot;
  final List<SetBonusCoverageGoal> setGoals;
  final List<CreatorLegendaryPiece> legendarySetPieces;
  final List<ArmorStatName> statPriorities;
  final Map<ArmorStatName, int> statModCounts;
  final Map<ArmorStatName, int> statConstraints;
  final List<int> artifactUnlocks;

  bool get hasExotic => exoticArmorHash != null;
  bool get hasStatConstraints => statConstraints.isNotEmpty;
}

/// Per-build graded score against optimizer output + exhaustive oracle.
class CreatorBenchmarkBuildScore {
  const CreatorBenchmarkBuildScore({
    required this.dimId,
    required this.name,
    required this.season,
    required this.exoticMet,
    required this.setBonusMet,
    required this.statConstraintsMet,
    required this.hardGate,
    required this.closeness,
    required this.rankComponent,
    required this.gradedScore,
    required this.top1EqualsOracle,
    required this.oracleRank,
    required this.oracleBestKey,
    required this.optimizerTopKey,
    required this.oracleObjective,
    required this.optimizerObjective,
    required this.oracleSatisfiable,
    required this.poolSize,
    this.emptyReasonCode,
    this.notes = const [],
  });

  final String dimId;
  final String name;
  final String season;
  final bool? exoticMet;
  final bool setBonusMet;
  final bool? statConstraintsMet;

  /// 1 when hard constraints hold on optimizer top-1; else 0.
  final double hardGate;
  final double closeness;
  final double rankComponent;

  /// [0,1] graded score (see creator_benchmark.dart formula).
  final double gradedScore;
  final bool top1EqualsOracle;

  /// 1-indexed rank of oracle-best in optimizer top-N; null if absent.
  final int? oracleRank;
  final String oracleBestKey;
  final String? optimizerTopKey;
  final int oracleObjective;
  final int? optimizerObjective;
  final bool oracleSatisfiable;
  final int poolSize;
  final String? emptyReasonCode;
  final List<String> notes;

  /// Optimizer top-1 misses oracle best despite satisfiable hard constraints.
  bool get isLikelyBug =>
      oracleSatisfiable && !top1EqualsOracle && hardGate == 1.0;
}

/// Aggregate benchmark report (serializable to JSON/markdown by the runner).
class CreatorBenchmarkReport {
  const CreatorBenchmarkReport({
    required this.rankingMode,
    required this.baselineFloor,
    required this.total,
    required this.meanScore,
    required this.medianScore,
    required this.p10Score,
    required this.top1MatchRate,
    required this.meanOracleRank,
    required this.oracleAlwaysSatisfiable,
    required this.oracleSkipped,
    required this.scores,
    required this.worst,
    required this.bugs,
    this.synergyMeanScore,
  });

  final ArmorOptimizeRankingMode rankingMode;
  final double baselineFloor;
  final int total;
  final double meanScore;
  final double medianScore;
  final double p10Score;
  final double top1MatchRate;
  final double? meanOracleRank;
  final bool oracleAlwaysSatisfiable;
  final int oracleSkipped;
  final List<CreatorBenchmarkBuildScore> scores;
  final List<CreatorBenchmarkBuildScore> worst;
  final List<CreatorBenchmarkBuildScore> bugs;

  /// Synergy mode mean graded score (toggle ON column from off-vs-on pass).
  final double? synergyMeanScore;

  Map<String, Object?> toJson() => {
        'rankingMode': rankingMode.name,
        'baselineFloor': baselineFloor,
        'total': total,
        'meanScore': meanScore,
        'medianScore': medianScore,
        'p10Score': p10Score,
        'top1MatchRate': top1MatchRate,
        'meanOracleRank': meanOracleRank,
        'oracleAlwaysSatisfiable': oracleAlwaysSatisfiable,
        'oracleSkipped': oracleSkipped,
        'synergyMeanScore': synergyMeanScore,
        'bugCount': bugs.length,
        'worst': [
          for (final w in worst)
            {
              'dimId': w.dimId,
              'name': w.name,
              'gradedScore': w.gradedScore,
              'hardGate': w.hardGate,
              'closeness': w.closeness,
              'rankComponent': w.rankComponent,
              'top1EqualsOracle': w.top1EqualsOracle,
              'oracleRank': w.oracleRank,
              'oracleBestKey': w.oracleBestKey,
              'optimizerTopKey': w.optimizerTopKey,
              'notes': w.notes,
            },
        ],
        'bugs': [
          for (final b in bugs)
            {
              'dimId': b.dimId,
              'name': b.name,
              'gradedScore': b.gradedScore,
              'oracleBestKey': b.oracleBestKey,
              'optimizerTopKey': b.optimizerTopKey,
              'oracleObjective': b.oracleObjective,
              'optimizerObjective': b.optimizerObjective,
              'notes': b.notes,
            },
        ],
        'formula':
            'graded = hardGate * (0.65 * closeness + 0.35 * rankComponent); '
            'hardGate=1 iff exotic+set+statConstraints; '
            'closeness=obj(opt)/obj(oracle); '
            'rankComponent=(N-r+1)/N if oracle in top-N else 0',
      };
}
