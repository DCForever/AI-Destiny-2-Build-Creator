/// Ranking helpers for [optimizeArmorCore] (standard vs future synergy mode).
library;

import '../models/optimizer.dart';
import '../models/soft_stats.dart';
import 'optimizer_score.dart';

/// Sort [combinations] under [rankingMode].
///
/// [ArmorOptimizeRankingMode.standard] uses [compareCombinations].
/// [ArmorOptimizeRankingMode.synergy] is a PR C placeholder and currently
/// delegates to the same ordering so toggle-off vs toggle-on benchmarks can
/// share one call site before synergy ranking ships.
List<ArmorCombination> rankArmorOptimizeCombinations({
  required List<ArmorCombination> combinations,
  required ArmorOptimizeRankingMode rankingMode,
  List<ArmorStatName> priorities = const [],
  bool preferReuse = false,
}) {
  final copy = List<ArmorCombination>.from(combinations);
  if (copy.length < 2) return copy;

  switch (rankingMode) {
    case ArmorOptimizeRankingMode.standard:
    case ArmorOptimizeRankingMode.synergy:
      // PR C will replace the synergy branch with synergy-aware ranking.
      copy.sort(
        (a, b) => compareCombinations(
          a.asRankable,
          b.asRankable,
          priorities,
          preferReuse,
        ),
      );
      return copy;
  }
}
