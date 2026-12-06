/// Ranking helpers for [optimizeArmorCore] (standard vs synergy mode).
library;

import '../models/optimizer.dart';
import '../models/soft_stats.dart';
import 'optimizer_score.dart';
import 'optimizer_synergy.dart';

/// Sort [combinations] under [rankingMode].
///
/// [ArmorOptimizeRankingMode.standard]: [compareCombinations] only.
/// [ArmorOptimizeRankingMode.synergy]: set-first (prefer kits that complete
/// [SynergyRankingContext.preferredSet], primary or alt), then loop-fit
/// stats via [priorities], then synergy tag bonus, then identity. When
/// [synergyContext] is null/empty or no candidates match the set target,
/// falls back to standard stat order for that step (fail-closed).
List<ArmorCombination> rankArmorOptimizeCombinations({
  required List<ArmorCombination> combinations,
  required ArmorOptimizeRankingMode rankingMode,
  List<ArmorStatName> priorities = const [],
  bool preferReuse = false,
  SynergyRankingContext? synergyContext,
}) {
  final copy = List<ArmorCombination>.from(combinations);
  if (copy.length < 2) return copy;

  switch (rankingMode) {
    case ArmorOptimizeRankingMode.standard:
      copy.sort(
        (a, b) => compareCombinations(
          a.asRankable,
          b.asRankable,
          priorities,
          preferReuse,
        ),
      );
      return copy;
    case ArmorOptimizeRankingMode.synergy:
      final ctx = synergyContext;
      if (ctx == null || ctx.isEmpty) {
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
      final preferred = ctx.preferredSet;
      final anySetMatch = preferred != null &&
          preferred.hasGoals &&
          copy.any((c) => combinationMatchesPreferredSet(c, preferred));
      copy.sort((a, b) {
        if (anySetMatch) {
          final aMatch = combinationMatchesPreferredSet(a, preferred);
          final bMatch = combinationMatchesPreferredSet(b, preferred);
          if (aMatch != bMatch) return aMatch ? -1 : 1;
        }
        final byStats = compareCombinations(
          a.asRankable,
          b.asRankable,
          priorities,
          preferReuse,
        );
        if (byStats != 0) return byStats;
        final aBonus = synergyBonusForArmorCombination(
          context: ctx,
          combination: a,
        );
        final bBonus = synergyBonusForArmorCombination(
          context: ctx,
          combination: b,
        );
        final bySynergy = bBonus.compareTo(aBonus);
        if (bySynergy != 0) return bySynergy;
        return compareArmorCombinationIdentity(a, b);
      });
      return copy;
  }
}
