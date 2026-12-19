/// Brute-force oracle for small armor pools: every valid kit, no prune.
///
/// Enumerates one piece per slot with at most one exotic, then scores with the
/// same public [buildCombination] / [sumAllStats] APIs the product uses.
/// Intended only for tiny synthetic pools in characterization tests.
library;

import 'package:destiny2_domain/destiny2_domain.dart';

/// Enumerate every valid kit under [constraints] with no prune step.
List<ArmorCombination> bruteForceOracleCombinations({
  required List<CandidatePiece> candidates,
  KitConstraints constraints = const KitConstraints(),
}) {
  final result = enumerateKits(
    groupBySlot(candidates),
    EnumerateOptions(constraints: constraints),
  );
  return [
    for (final kit in result.kits) buildCombination(kit),
  ];
}

/// Rank oracle kits by total Armor 3.0 stats (higher first).
List<ArmorCombination> bruteForceOracleByTotalStats({
  required List<CandidatePiece> candidates,
  KitConstraints constraints = const KitConstraints(),
}) {
  final combos = bruteForceOracleCombinations(
    candidates: candidates,
    constraints: constraints,
  );
  combos.sort(
    (a, b) => sumAllStats(b.estimatedStats) - sumAllStats(a.estimatedStats),
  );
  return combos;
}

/// Sorted instance-id key for kit identity comparisons.
String oracleKitInstanceKey(ArmorCombination combo) {
  final ids = [for (final p in combo.pieces) p.instanceId]..sort();
  return ids.join('|');
}
