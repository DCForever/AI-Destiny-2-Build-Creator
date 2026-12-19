/// Synthetic Warlock armor pools for Builds Optimize characterization tests.
///
/// Named pieces with controllable stats, exotic flags, and set keys.
/// No real DIM share URLs, tokens, membership IDs, or personal data.
library;

import 'package:destiny2_domain/destiny2_domain.dart';

/// One named Warlock armor copy for optimizer harness pools.
FillInInventoryItem optimizerPoolPiece({
  required String name,
  required EquipmentSlot slot,
  required int itemHash,
  required String instanceId,
  bool isExotic = false,
  int? armorSetHash,
  Map<ArmorStatName, int> statValues = const {},
  String location = 'vault',
}) {
  final filled = <ArmorStatName, int>{
    for (final s in ArmorStatName.all) s: statValues[s] ?? 0,
  };
  return FillInInventoryItem(
    instanceId: instanceId,
    itemHash: itemHash,
    slot: slot,
    isExotic: isExotic,
    guardianClass: GuardianClass.warlock,
    armorSetHash: isExotic ? null : armorSetHash,
    name: name,
    location: location,
    statValues: filled,
  );
}

/// Small Warlock board: two legendaries per slot (Techsec + Other) plus one
/// exotic legs piece. Small enough for brute-force oracle enumeration.
List<FillInInventoryItem> warlockHarnessPool({
  int techsecSetHash = 501,
  int otherSetHash = 777,
  int exoticItemHash = 9001,
  Map<ArmorStatName, int> techsecStats = const {
    ArmorStatName.weapons: 22,
    ArmorStatName.health: 18,
  },
  Map<ArmorStatName, int> otherStats = const {
    ArmorStatName.weapons: 8,
    ArmorStatName.health: 20,
  },
  Map<ArmorStatName, int> exoticStats = const {
    ArmorStatName.weapons: 12,
    ArmorStatName.health: 16,
    ArmorStatName.melee: 10,
  },
}) {
  final out = <FillInInventoryItem>[];
  for (final slot in EquipmentSlot.armorSlots) {
    out.add(
      optimizerPoolPiece(
        name: 'Techsec ${slot.wireName}',
        slot: slot,
        itemHash: 5010 + slot.index,
        instanceId: 'tech-${slot.wireName}',
        armorSetHash: techsecSetHash,
        statValues: techsecStats,
      ),
    );
    out.add(
      optimizerPoolPiece(
        name: 'Other ${slot.wireName}',
        slot: slot,
        itemHash: 6010 + slot.index,
        instanceId: 'other-${slot.wireName}',
        armorSetHash: otherSetHash,
        statValues: otherStats,
      ),
    );
  }
  out.add(
    optimizerPoolPiece(
      name: 'Harness Exotic Legs',
      slot: EquipmentSlot.legs,
      itemHash: exoticItemHash,
      instanceId: 'exotic-legs',
      isExotic: true,
      statValues: exoticStats,
      location: 'character',
    ),
  );
  return out;
}

/// Map legendary item hashes in [warlockHarnessPool] to display set keys.
Map<int, String> warlockHarnessSetKeyByItemHash({
  String techsecKey = 'Techsec',
  String otherKey = 'Other',
}) {
  final keys = <int, String>{};
  for (final slot in EquipmentSlot.armorSlots) {
    keys[5010 + slot.index] = techsecKey;
    keys[6010 + slot.index] = otherKey;
  }
  return keys;
}

/// Tiny pool for total-stats oracle checks: one clear high-total kit.
///
/// Per slot: `*-hi` (higher totals) and `*-lo` (lower). No dual exotic path.
List<FillInInventoryItem> warlockTotalStatsOraclePool() {
  FillInInventoryItem hi(EquipmentSlot slot, int weapons) {
    return optimizerPoolPiece(
      name: 'Hi ${slot.wireName}',
      slot: slot,
      itemHash: 100 + slot.index,
      instanceId: 'hi-${slot.wireName}',
      armorSetHash: 100,
      statValues: {
        ArmorStatName.weapons: weapons,
        ArmorStatName.health: 20,
        ArmorStatName.melee: 10,
        ArmorStatName.grenade: 10,
        ArmorStatName.superStat: 10,
        ArmorStatName.classStat: 10,
      },
    );
  }

  FillInInventoryItem lo(EquipmentSlot slot, int weapons) {
    return optimizerPoolPiece(
      name: 'Lo ${slot.wireName}',
      slot: slot,
      itemHash: 200 + slot.index,
      instanceId: 'lo-${slot.wireName}',
      armorSetHash: 200,
      statValues: {
        ArmorStatName.weapons: weapons,
        ArmorStatName.health: 5,
        ArmorStatName.melee: 5,
        ArmorStatName.grenade: 5,
        ArmorStatName.superStat: 5,
        ArmorStatName.classStat: 5,
      },
    );
  }

  return [
    hi(EquipmentSlot.helmet, 30),
    lo(EquipmentSlot.helmet, 5),
    hi(EquipmentSlot.arms, 30),
    lo(EquipmentSlot.arms, 5),
    hi(EquipmentSlot.chest, 30),
    lo(EquipmentSlot.chest, 5),
    hi(EquipmentSlot.legs, 30),
    lo(EquipmentSlot.legs, 5),
    hi(EquipmentSlot.classItem, 30),
    lo(EquipmentSlot.classItem, 5),
  ];
}

/// Pool for locked-exotic domain checks: exotic helmet + legendary alt + flats.
List<CandidatePiece> lockedExoticHarnessCandidates({
  int lockedExoticHash = 9001,
}) {
  CandidatePiece piece({
    required EquipmentSlot slot,
    required int itemHash,
    required String instanceId,
    bool isExotic = false,
    Map<ArmorStatName, int> stats = const {},
  }) {
    final filled = <ArmorStatName, int>{
      for (final s in ArmorStatName.all) s: stats[s] ?? 10,
    };
    return CandidatePiece(
      slot: slot,
      itemHash: itemHash,
      instanceId: instanceId,
      itemName: instanceId,
      isExotic: isExotic,
      setBonusKey: isExotic ? null : 'set:1',
      statValues: filled,
    );
  }

  return [
    piece(
      slot: EquipmentSlot.helmet,
      itemHash: lockedExoticHash,
      instanceId: 'h-ex',
      isExotic: true,
      stats: const {ArmorStatName.weapons: 10},
    ),
    piece(
      slot: EquipmentSlot.helmet,
      itemHash: 8001,
      instanceId: 'h-leg',
      stats: const {ArmorStatName.weapons: 40},
    ),
    piece(
      slot: EquipmentSlot.arms,
      itemHash: 2,
      instanceId: 'a1',
      stats: const {ArmorStatName.weapons: 20},
    ),
    piece(
      slot: EquipmentSlot.arms,
      itemHash: 22,
      instanceId: 'a2',
      stats: const {ArmorStatName.weapons: 15},
    ),
    piece(
      slot: EquipmentSlot.chest,
      itemHash: 3,
      instanceId: 'c1',
    ),
    piece(
      slot: EquipmentSlot.legs,
      itemHash: 4,
      instanceId: 'l1',
    ),
    piece(
      slot: EquipmentSlot.classItem,
      itemHash: 5,
      instanceId: 'ci1',
    ),
  ];
}
