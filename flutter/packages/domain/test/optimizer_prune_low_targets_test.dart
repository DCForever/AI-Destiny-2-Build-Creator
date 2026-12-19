/// BUG-20261218-024 regression: pruning must not drop pieces that suit a low
/// stat target.
library;

import 'package:destiny2_domain/destiny2_domain.dart';
import 'package:test/test.dart';

CandidatePiece piece(
  EquipmentSlot slot,
  int hash,
  Map<ArmorStatName, int> stats, {
  String? instanceId,
}) =>
    CandidatePiece(
      slot: slot,
      itemHash: hash,
      instanceId: instanceId ?? '${slot.wireName}-$hash',
      isExotic: false,
      statValues: stats,
    );

void main() {
  test('low stat target keeps the piece closest to it through pruning', () {
    // Other four slots: one piece each, Melee 4 each (16 Melee total).
    final others = [
      for (final slot in armorOptimizerSlots)
        if (slot != EquipmentSlot.helmet)
          piece(slot, 100 + slot.index, const {
            ArmorStatName.melee: 4,
            ArmorStatName.weapons: 20,
            ArmorStatName.health: 20,
          }),
    ];
    // Helmet: 18 high-total pieces with Melee 20 (kit Melee 36), plus one
    // low-total piece with Melee 4 (kit Melee exactly 20).
    final helmets = [
      for (var i = 0; i < 18; i++)
        piece(EquipmentSlot.helmet, 200 + i, const {
          ArmorStatName.melee: 20,
          ArmorStatName.weapons: 30,
          ArmorStatName.health: 30,
          ArmorStatName.grenade: 10,
        }),
      piece(
        EquipmentSlot.helmet,
        299,
        const {ArmorStatName.melee: 4, ArmorStatName.health: 2},
        instanceId: 'helmet-low-target',
      ),
    ];

    final response = optimizeArmorCore(ArmorOptimizeRequest(
      candidates: [...others, ...helmets],
      statThresholds: const {ArmorStatName.melee: 20},
      requireThresholds: false,
      maxResults: 50,
    ));

    expect(response.combinations, isNotEmpty);
    final keptLow = response.combinations.any(
      (c) => c.pieces.any((p) => p.instanceId == 'helmet-low-target'),
    );
    expect(
      keptLow,
      isTrue,
      reason: 'BUG-024: top-16 prune by highest stats dropped the low-target piece',
    );
  });
}
