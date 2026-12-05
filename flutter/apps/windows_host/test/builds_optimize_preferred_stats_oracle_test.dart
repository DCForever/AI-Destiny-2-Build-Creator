/// Preferred-stat closeness through the real domain search + host re-rank.
///
/// Mirrors BuildsOptimizeController: maximizePriorities for targets ≥70
/// (Weapons only here), then [rankCombinationsByPreferredStatCloseness].
/// Includes a planted on-target kit whose pieces lose a small prune K on
/// Weapons, plus literal goldens independent of the shared scorer.
library;

import 'package:destiny2_domain/destiny2_domain.dart';
import 'package:destiny2_windows_host/optimize/builds_optimize_preferred_stats.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  // Targets: Melee 20 / Health 30 / Weapons 110 (product example).
  //
  // Per-slot pair:
  //   *-close: H6 M4 W22 G1 S1 C1 → five-close kit hits targets exactly
  //   *-max:   H20 M20, Weapons = 22 + 2^slot so every kit has a unique W
  //            (and thus unique closeness distance)
  //
  // Hand arithmetic for five-close:
  //   H=30 M=20 W=110 G=5 S=5 C=5 → distance 0
  // five-max (W deltas 1+2+4+8+16):
  //   H=100 M=100 W=110+31=141
  //   dist = 70*30 + 80*20 + 31*110 = 2100+1600+3410 = 7110
  //
  // Small prune K: each *-max Weapons > 22, so k:1 drops *-close.
  const targets = {
    ArmorStatName.melee: 20,
    ArmorStatName.health: 30,
    ArmorStatName.weapons: 110,
  };
  const maximizePriorities = [ArmorStatName.weapons];
  const goldenClosestIds = [
    'h-close',
    'a-close',
    'c-close',
    'l-close',
    'ci-close',
  ];
  const goldenFarIds = [
    'h-max',
    'a-max',
    'c-max',
    'l-max',
    'ci-max',
  ];
  const goldenFarWeapons = 141; // 22*5 + (1+2+4+8+16)
  const goldenFarDistance = 7110;

  test('skeptic_preferred_closeness_through_real_search_matches_oracle_golden',
      () {
    final pool = _preferredPool();

    // Document: a small prune K drops the on-target pieces.
    for (final slot in armorOptimizerSlots) {
      final slotPieces = pool.where((p) => p.slot == slot).toList();
      final pruned = prunePiecesForSlot(
        slotPieces,
        const PruneOptions(priorities: maximizePriorities, k: 1),
      );
      expect(
        pruned.any((p) => p.instanceId.endsWith('-close')),
        isFalse,
        reason: 'k:1 on Weapons must drop the planted close piece in $slot',
      );
    }

    // Real domain optimizer (no mocked runner) — same shape as the host.
    final response = optimizeArmorCore(
      ArmorOptimizeRequest(
        candidates: pool,
        statPriorities: maximizePriorities,
        statThresholds: targets,
        requireThresholds: false,
        preferReuse: true,
        maxResults: 50,
      ),
    );
    expect(response.combinations.length, 32); // 2^5, no dual exotic

    final ranked = rankCombinationsByPreferredStatCloseness(
      combinations: response.combinations,
      targets: targets,
    );

    // Independent oracle over the full Cartesian (no prune).
    final oracle = _oracleByPreferredDistance(pool: pool, targets: targets);

    expect(_kitKey(ranked.first), _kitKey(oracle.first));
    expect(_kitKey(ranked.first), _kitKeyFromIds(goldenClosestIds));
    expect(
      preferredStatDistanceScore(
        estimatedStats: ranked.first.estimatedStats,
        targets: targets,
      ),
      0,
    );
    expect(ranked.first.estimatedStats[ArmorStatName.health], 30);
    expect(ranked.first.estimatedStats[ArmorStatName.melee], 20);
    expect(ranked.first.estimatedStats[ArmorStatName.weapons], 110);

    // Full top-N: unique distances ⇒ product re-rank == distance oracle.
    expect(
      [for (final c in ranked) _kitKey(c)],
      [for (final c in oracle) _kitKey(c)],
    );

    // Negative: planted far (all-max) kit is not first.
    expect(_kitKey(ranked.first), isNot(_kitKeyFromIds(goldenFarIds)));
    expect(_kitKey(ranked.last), _kitKeyFromIds(goldenFarIds));
    expect(ranked.last.estimatedStats[ArmorStatName.weapons], goldenFarWeapons);
    expect(
      preferredStatDistanceScore(
        estimatedStats: ranked.last.estimatedStats,
        targets: targets,
      ),
      goldenFarDistance,
    );
  });
}

List<ArmorCombination> _oracleByPreferredDistance({
  required List<CandidatePiece> pool,
  required Map<ArmorStatName, int> targets,
}) {
  final enumerated = enumerateKits(
    groupBySlot(pool),
    const EnumerateOptions(),
  );
  final combos = [
    for (final kit in enumerated.kits) buildCombination(kit),
  ];
  final indexed = <({String key, ArmorCombination combo, int distance})>[
    for (final combo in combos)
      (
        key: _kitKey(combo),
        combo: combo,
        distance: preferredStatDistanceScore(
          estimatedStats: combo.estimatedStats,
          targets: targets,
        ),
      ),
  ];
  indexed.sort((a, b) {
    final byDistance = a.distance.compareTo(b.distance);
    if (byDistance != 0) return byDistance;
    return a.key.compareTo(b.key);
  });
  return [for (final row in indexed) row.combo];
}

String _kitKey(ArmorCombination combo) =>
    _kitKeyFromIds(combo.pieces.map((p) => p.instanceId));

String _kitKeyFromIds(Iterable<String> ids) {
  final sorted = ids.toList()..sort();
  return sorted.join('|');
}

List<CandidatePiece> _preferredPool() {
  CandidatePiece close(EquipmentSlot slot, int hash, String id) {
    return CandidatePiece(
      slot: slot,
      itemHash: hash,
      instanceId: id,
      isExotic: false,
      statValues: const {
        ArmorStatName.health: 6,
        ArmorStatName.melee: 4,
        ArmorStatName.grenade: 1,
        ArmorStatName.superStat: 1,
        ArmorStatName.classStat: 1,
        ArmorStatName.weapons: 22,
      },
    );
  }

  // Unique Weapons deltas (powers of two) ⇒ unique kit W ⇒ unique distance.
  CandidatePiece maxPiece(
    EquipmentSlot slot,
    int hash,
    String id, {
    required int weaponsDelta,
  }) {
    return CandidatePiece(
      slot: slot,
      itemHash: hash,
      instanceId: id,
      isExotic: false,
      statValues: {
        ArmorStatName.health: 20,
        ArmorStatName.melee: 20,
        ArmorStatName.grenade: 20,
        ArmorStatName.superStat: 20,
        ArmorStatName.classStat: 20,
        ArmorStatName.weapons: 22 + weaponsDelta,
      },
    );
  }

  return [
    close(EquipmentSlot.helmet, 1, 'h-close'),
    maxPiece(EquipmentSlot.helmet, 11, 'h-max', weaponsDelta: 1),
    close(EquipmentSlot.arms, 2, 'a-close'),
    maxPiece(EquipmentSlot.arms, 12, 'a-max', weaponsDelta: 2),
    close(EquipmentSlot.chest, 3, 'c-close'),
    maxPiece(EquipmentSlot.chest, 13, 'c-max', weaponsDelta: 4),
    close(EquipmentSlot.legs, 4, 'l-close'),
    maxPiece(EquipmentSlot.legs, 14, 'l-max', weaponsDelta: 8),
    close(EquipmentSlot.classItem, 5, 'ci-close'),
    maxPiece(EquipmentSlot.classItem, 15, 'ci-max', weaponsDelta: 16),
  ];
}
