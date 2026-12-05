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

/// Per-build score against optimizer output.
class CreatorBenchmarkBuildScore {
  const CreatorBenchmarkBuildScore({
    required this.dimId,
    required this.name,
    required this.season,
    required this.exoticMet,
    required this.setBonusMet,
    required this.statConstraintsMet,
    required this.topPriorityMet,
    required this.passed,
    this.emptyReasonCode,
    this.notes = const [],
    this.satisfyingKitPresent = true,
  });

  final String dimId;
  final String name;
  final String season;
  final bool? exoticMet;
  final bool setBonusMet;
  final bool? statConstraintsMet;
  final bool? topPriorityMet;
  final bool passed;
  final String? emptyReasonCode;
  final List<String> notes;

  /// Inventory was constructed to include a kit that meets exotic + set goals.
  final bool satisfyingKitPresent;

  /// True when the optimizer failed despite a satisfiable inventory.
  bool get isLikelyBug =>
      satisfyingKitPresent &&
      (!setBonusMet ||
          exoticMet == false ||
          statConstraintsMet == false ||
          (emptyReasonCode != null && !passed));
}

/// Aggregate benchmark report (serializable to JSON/markdown by the runner).
class CreatorBenchmarkReport {
  const CreatorBenchmarkReport({
    required this.rankingMode,
    required this.baselineFloor,
    required this.total,
    required this.passed,
    required this.exoticRate,
    required this.setBonusRate,
    required this.statConstraintsRate,
    required this.topPriorityRate,
    required this.passRate,
    required this.scores,
    required this.failures,
    required this.bugs,
  });

  final ArmorOptimizeRankingMode rankingMode;
  final double baselineFloor;
  final int total;
  final int passed;
  final double exoticRate;
  final double setBonusRate;
  final double? statConstraintsRate;
  final double? topPriorityRate;
  final double passRate;
  final List<CreatorBenchmarkBuildScore> scores;
  final List<CreatorBenchmarkBuildScore> failures;
  final List<CreatorBenchmarkBuildScore> bugs;

  Map<String, Object?> toJson() => {
        'rankingMode': rankingMode.name,
        'baselineFloor': baselineFloor,
        'total': total,
        'passed': passed,
        'passRate': passRate,
        'exoticRate': exoticRate,
        'setBonusRate': setBonusRate,
        'statConstraintsRate': statConstraintsRate,
        'topPriorityRate': topPriorityRate,
        'failureCount': failures.length,
        'bugCount': bugs.length,
        'failures': [
          for (final f in failures)
            {
              'dimId': f.dimId,
              'name': f.name,
              'season': f.season,
              'exoticMet': f.exoticMet,
              'setBonusMet': f.setBonusMet,
              'statConstraintsMet': f.statConstraintsMet,
              'topPriorityMet': f.topPriorityMet,
              'emptyReasonCode': f.emptyReasonCode,
              'notes': f.notes,
              'isLikelyBug': f.isLikelyBug,
            },
        ],
        'bugs': [
          for (final b in bugs)
            {
              'dimId': b.dimId,
              'name': b.name,
              'season': b.season,
              'notes': b.notes,
              'emptyReasonCode': b.emptyReasonCode,
            },
        ],
      };
}
