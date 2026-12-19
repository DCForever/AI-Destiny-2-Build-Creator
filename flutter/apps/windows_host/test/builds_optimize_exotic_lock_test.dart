/// BUG-20261218-017 regression: Optimize must keep the build's exotic armor.
library;

import 'package:destiny2_domain/destiny2_domain.dart';
import 'package:destiny2_windows_host/builds_mock/builds_mock_models.dart';
import 'package:destiny2_windows_host/optimize/builds_optimize_controller.dart';
import 'package:flutter_test/flutter_test.dart';

import 'support/optimizer_request_capture.dart';
import 'support/optimizer_test_pool.dart';

const swarmersHash = 7001;
const otherExoticHash = 7002;

/// Thin alias over [optimizerPoolPiece] for the BUG-017 pool shape.
FillInInventoryItem armorItem({
  required EquipmentSlot slot,
  required int itemHash,
  required String name,
  Map<ArmorStatName, int> stats = const {},
  bool isExotic = false,
}) {
  return optimizerPoolPiece(
    name: name,
    slot: slot,
    itemHash: itemHash,
    instanceId: 'i-$itemHash',
    isExotic: isExotic,
    armorSetHash: isExotic ? null : 501,
    statValues: stats,
  );
}

List<FillInInventoryItem> oneLegendaryPerSlot() => [
      for (final slot in EquipmentSlot.armorSlots)
        armorItem(
          slot: slot,
          itemHash: 5000 + slot.index,
          name: 'Leg ${slot.wireName}',
          stats: const {ArmorStatName.health: 15, ArmorStatName.weapons: 15},
        ),
    ];

MockBuild swarmersBuild() => const MockBuild(
      id: 'bug017',
      name: 'Swarmers build',
      subclass: 'Strand',
      exoticArmor: 'Swarmers',
      exoticWeapon: '',
      slots: [
        MockSlotAssignment(
          slot: 'legs',
          setId: 'exotic',
          pieceName: 'Swarmers',
          isExoticSlot: true,
        ),
      ],
      loop: '',
      artifact: MockArtifact(name: '—', season: '—'),
      setBonuses: [],
      stats: [],
    );

List<FillInInventoryItem> pool() => [
      ...oneLegendaryPerSlot(),
      // Build exotic: lower stats.
      armorItem(
        slot: EquipmentSlot.legs,
        itemHash: swarmersHash,
        name: 'Swarmers',
        stats: const {ArmorStatName.health: 10},
        isExotic: true,
      ),
      // Different exotic with higher stats, so an unlocked search prefers it.
      armorItem(
        slot: EquipmentSlot.arms,
        itemHash: otherExoticHash,
        name: 'Other Exotic Arms',
        stats: const {ArmorStatName.health: 30, ArmorStatName.weapons: 30},
        isExotic: true,
      ),
    ];

void main() {
  test('Optimize keeps the build exotic armor and only returns kits with it',
      () async {
    final capture = OptimizerRequestCapture();
    final c = BuildsOptimizeController(
      loadArmorItems: () async => pool(),
      optimizeRunner: capture.runner,
    );
    await c.refreshArmorCsv();
    await c.runOptimize(build: swarmersBuild(), mode: BuildsOptimizeMode.panel);

    expect(capture.requests, hasLength(1));
    expect(
      capture.lastRequest!.constraints.lockedExoticItemHash,
      swarmersHash,
      reason: 'BUG-017: Builds Optimize must lock the build exotic armor',
    );

    final combos = c.combinations;
    expect(combos, isNotEmpty);
    for (final combo in combos) {
      expect(
        combo.pieces.any((p) => p.itemHash == swarmersHash),
        isTrue,
        reason: 'BUG-017: every result must contain the build exotic',
      );
    }

    final applied = await c.applySelectedResult(build: swarmersBuild(), index: 0);
    expect(applied, isNotNull);
    expect(
      applied!.exoticArmor,
      'Swarmers',
      reason: 'BUG-017: Apply must not replace the build exotic armor',
    );
  });

  test(
    'Optimize leaves lockedExoticItemHash null when build exotic is absent from pool',
    () async {
      final capture = OptimizerRequestCapture();
      final c = BuildsOptimizeController(
        loadArmorItems: () async => [
          ...oneLegendaryPerSlot(),
          armorItem(
            slot: EquipmentSlot.arms,
            itemHash: otherExoticHash,
            name: 'Other Exotic Arms',
            stats: const {ArmorStatName.health: 30, ArmorStatName.weapons: 30},
            isExotic: true,
          ),
        ],
        optimizeRunner: capture.runner,
      );
      await c.refreshArmorCsv();
      await c.runOptimize(
        build: swarmersBuild(),
        mode: BuildsOptimizeMode.panel,
      );

      expect(capture.requests, hasLength(1));
      expect(
        capture.lastRequest!.constraints.lockedExoticItemHash,
        isNull,
        reason: 'BUG-017: missing pool exotic must not lock or crash',
      );
      expect(c.error, isNull);
    },
  );
}
