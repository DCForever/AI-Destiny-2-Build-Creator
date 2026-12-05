/// Test-only helpers for brute-force armor-optimizer oracles.
///
/// Enumerates every valid five-slot kit **without** prune, then scores/orders
/// with the same public APIs the product uses ([buildCombination],
/// [compareCombinations]). Production code is not imported from here.
library;

import 'package:destiny2_domain/destiny2_domain.dart';

/// Build a tiny inventory piece with explicit stats (defaults fill missing keys).
CandidatePiece oraclePiece({
  required EquipmentSlot slot,
  required int itemHash,
  required String instanceId,
  bool isExotic = false,
  String? setBonusKey,
  Map<ArmorStatName, int> stats = const {},
  List<ReuseSetRef> usedInSets = const [],
}) {
  final filled = <ArmorStatName, int>{
    for (final name in ArmorStatName.all) name: stats[name] ?? 0,
  };
  return CandidatePiece(
    slot: slot,
    itemHash: itemHash,
    instanceId: instanceId,
    isExotic: isExotic,
    setBonusKey: setBonusKey,
    statValues: filled,
    usedInSets: usedInSets,
  );
}

/// Canonical kit identity: sorted instance IDs joined by `|`.
String kitInstanceKeyFromIds(Iterable<String> instanceIds) {
  final ids = instanceIds.toList()..sort();
  return ids.join('|');
}

String kitInstanceKeyFromCandidates(List<CandidatePiece> kit) =>
    kitInstanceKeyFromIds(kit.map((p) => p.instanceId));

String kitInstanceKeyFromCombination(ArmorCombination combo) =>
    kitInstanceKeyFromIds(combo.pieces.map((p) => p.instanceId));

/// Exact set of valid kit keys under [constraints] — no prune, no ranking.
Set<String> oracleAllowedKitKeys({
  required List<CandidatePiece> candidates,
  KitConstraints constraints = const KitConstraints(),
}) {
  final result = enumerateKits(
    groupBySlot(candidates),
    EnumerateOptions(constraints: constraints),
  );
  return {
    for (final kit in result.kits) kitInstanceKeyFromCandidates(kit),
  };
}

/// Brute-force rank every valid kit with product scoring (no prune).
List<ArmorCombination> oracleEnumerateAndRank({
  required List<CandidatePiece> candidates,
  KitConstraints constraints = const KitConstraints(),
  List<ArmorStatName> priorities = const [],
  bool preferReuse = false,
}) {
  final result = enumerateKits(
    groupBySlot(candidates),
    EnumerateOptions(constraints: constraints),
  );
  final combos = [
    for (final kit in result.kits) buildCombination(kit),
  ];
  final priorityList = priorities.isEmpty ? null : priorities;
  combos.sort(
    (a, b) => compareCombinations(
      a.asRankable,
      b.asRankable,
      priorityList,
      preferReuse,
    ),
  );
  return combos;
}

List<String> combinationInstanceIds(ArmorCombination combo) =>
    [for (final p in combo.pieces) p.instanceId];

Map<ArmorStatName, int> statsOf(ArmorCombination combo) =>
    Map<ArmorStatName, int>.from(combo.estimatedStats);
