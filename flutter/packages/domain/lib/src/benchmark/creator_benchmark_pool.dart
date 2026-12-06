/// Deterministic synthetic Warlock near-miss pool (DBD-35).
/// Satisfying kit + decoys; ~3–4 pieces/slot for CI-friendly oracles.
library;

import '../models/equipment.dart';
import '../models/optimizer.dart';
import '../models/soft_stats.dart';
import 'creator_benchmark_types.dart';

class _SeededRng {
  _SeededRng(int seed) : _state = seed & 0x7fffffff;
  int _state;
  int nextInt(int max) {
    if (max <= 0) return 0;
    _state = (_state * 1103515245 + 12345) & 0x7fffffff;
    return _state % max;
  }
}

EquipmentSlot? _slotFromWire(String? wire) {
  if (wire == null) return null;
  return EquipmentSlot.tryParse(wire) ??
      (wire == 'class' ? EquipmentSlot.classItem : null);
}

Map<ArmorStatName, int> _filled(
  Map<ArmorStatName, int> partial, {
  int fill = 8,
}) {
  return {
    for (final name in ArmorStatName.all) name: partial[name] ?? fill,
  };
}

/// Strong on the *first* creator priority; quieter elsewhere (+ constraints).
Map<ArmorStatName, int> _bestStats(
  CreatorBenchmarkTarget target,
  _SeededRng rng,
) {
  final out = <ArmorStatName, int>{
    for (final name in ArmorStatName.all) name: 10 + rng.nextInt(3),
  };
  final pris = target.statPriorities;
  for (var i = 0; i < pris.length; i++) {
    // Peaked primary so reversed-priority bait can win under wrong ranking.
    out[pris[i]] = i == 0 ? 52 : 14 - i;
  }
  if (target.statConstraints.isNotEmpty) {
    for (final e in target.statConstraints.entries) {
      final perPiece = (e.value / 5).ceil() + 4;
      if ((out[e.key] ?? 0) < perPiece) out[e.key] = perPiece;
    }
  }
  return out;
}

/// Same set / exotic identity but weaker on priorities (near-miss).
Map<ArmorStatName, int> _weakPriorityStats(
  CreatorBenchmarkTarget target,
  _SeededRng rng,
) {
  final out = <ArmorStatName, int>{
    for (final name in ArmorStatName.all) name: 18 + rng.nextInt(6),
  };
  for (final p in target.statPriorities) {
    out[p] = 10 + rng.nextInt(4);
  }
  return out;
}

/// High on the *last* priority, low on the first — traps reversed ranking.
Map<ArmorStatName, int> _invertedPriorityStats(
  CreatorBenchmarkTarget target,
  _SeededRng rng,
) {
  final out = <ArmorStatName, int>{
    for (final name in ArmorStatName.all) name: 10 + rng.nextInt(3),
  };
  final pris = target.statPriorities;
  if (pris.isEmpty) return out;
  for (var i = 0; i < pris.length; i++) {
    final isLast = i == pris.length - 1;
    out[pris[i]] = isLast ? 52 : 11;
  }
  if (target.statConstraints.isNotEmpty) {
    for (final e in target.statConstraints.entries) {
      final perPiece = (e.value / 5).ceil() + 4;
      if ((out[e.key] ?? 0) < perPiece) out[e.key] = perPiece;
    }
  }
  return out;
}

/// High raw totals on non-priority / wrong-set bait.
Map<ArmorStatName, int> _highTotalWrongStats(_SeededRng rng) {
  return {
    for (final name in ArmorStatName.all) name: 40 + rng.nextInt(8),
  };
}

/// Meets constraint columns but poor priorities (suboptimal combo bait).
Map<ArmorStatName, int> _constraintBaitStats(
  CreatorBenchmarkTarget target,
  _SeededRng rng,
) {
  final out = <ArmorStatName, int>{
    for (final name in ArmorStatName.all) name: 8 + rng.nextInt(4),
  };
  for (final e in target.statConstraints.entries) {
    out[e.key] = (e.value / 5).ceil() + 6;
  }
  for (final p in target.statPriorities) {
    if (!target.statConstraints.containsKey(p)) {
      out[p] = 6 + rng.nextInt(3);
    }
  }
  return out;
}

CandidatePiece _piece({
  required EquipmentSlot slot,
  required int itemHash,
  required String instanceId,
  required bool isExotic,
  String? setBonusKey,
  required Map<ArmorStatName, int> stats,
}) {
  return CandidatePiece(
    slot: slot,
    itemHash: itemHash,
    instanceId: instanceId,
    isExotic: isExotic,
    setBonusKey: isExotic ? null : setBonusKey,
    statValues: _filled(stats),
  );
}

/// Build a per-target synthetic inventory with near-miss decoys.
List<CandidatePiece> syntheticPoolForCreatorTarget(
  CreatorBenchmarkTarget target, {
  int seed = 35,
}) {
  final rng = _SeededRng(seed ^ target.dimId.hashCode ^ target.name.hashCode);
  final pieces = <CandidatePiece>[];
  final bestSlots = <EquipmentSlot>{};

  // --- Satisfying kit (oracle should prefer these) ---
  if (target.exoticArmorHash != null && target.exoticSlot != null) {
    pieces.add(
      _piece(
        slot: target.exoticSlot!,
        itemHash: target.exoticArmorHash!,
        instanceId: 'ex-best-${target.exoticArmorHash}',
        isExotic: true,
        stats: _bestStats(target, rng),
      ),
    );
    bestSlots.add(target.exoticSlot!);
  }

  final byGoal = <String, List<CreatorLegendaryPiece>>{};
  for (final g in target.setGoals) {
    byGoal[g.setBonusKey] = [
      for (final p in target.legendarySetPieces)
        if (p.setBonusKey == g.setBonusKey) p,
    ];
  }

  for (final goal in target.setGoals) {
    final candidates = byGoal[goal.setBonusKey] ?? const [];
    var placed = 0;
    for (final p in candidates) {
      if (bestSlots.contains(p.slot)) continue;
      if (placed >= goal.minPieces) break;
      pieces.add(
        _piece(
          slot: p.slot,
          itemHash: p.hash,
          instanceId: 'set-best-${goal.setBonusKey}-${p.slot.wireName}',
          isExotic: false,
          setBonusKey: goal.setBonusKey,
          stats: _bestStats(target, rng),
        ),
      );
      bestSlots.add(p.slot);
      placed += 1;
    }
    var pad = 0;
    for (final slot in EquipmentSlot.armorSlots) {
      if (placed >= goal.minPieces) break;
      if (bestSlots.contains(slot)) continue;
      pieces.add(
        _piece(
          slot: slot,
          itemHash: 900000000 + goal.setBonusKey.hashCode.abs() % 100000 + pad,
          instanceId: 'setpad-best-${goal.setBonusKey}-${slot.wireName}',
          isExotic: false,
          setBonusKey: goal.setBonusKey,
          stats: _bestStats(target, rng),
        ),
      );
      bestSlots.add(slot);
      placed += 1;
      pad += 1;
    }
  }

  for (final slot in EquipmentSlot.armorSlots) {
    if (bestSlots.contains(slot)) continue;
    pieces.add(
      _piece(
        slot: slot,
        itemHash: 800000000 + slot.index,
        instanceId: 'fill-best-${slot.wireName}',
        isExotic: false,
        setBonusKey: 'FillerSet',
        stats: _bestStats(target, rng),
      ),
    );
    bestSlots.add(slot);
  }

  // --- Near-miss decoys (one of each kind per relevant slot) ---
  for (final goal in target.setGoals) {
    for (final slot in EquipmentSlot.armorSlots) {
      // Same set, weaker priorities.
      pieces.add(
        _piece(
          slot: slot,
          itemHash: 910000000 + goal.setBonusKey.hashCode.abs() % 50000 + slot.index,
          instanceId: 'near-sameset-weak-${goal.setBonusKey}-${slot.wireName}',
          isExotic: false,
          setBonusKey: goal.setBonusKey,
          stats: _weakPriorityStats(target, rng),
        ),
      );
      // Same set, inverted priority bait (wins only under reversed ranking).
      if (target.statPriorities.length >= 2) {
        pieces.add(
          _piece(
            slot: slot,
            itemHash:
                920000000 + goal.setBonusKey.hashCode.abs() % 50000 + slot.index,
            instanceId:
                'near-sameset-invert-${goal.setBonusKey}-${slot.wireName}',
            isExotic: false,
            setBonusKey: goal.setBonusKey,
            stats: _invertedPriorityStats(target, rng),
          ),
        );
      }
    }
  }

  for (final slot in EquipmentSlot.armorSlots) {
    pieces.add(
      _piece(
        slot: slot,
        itemHash: 720000000 + slot.index,
        instanceId: 'near-offset-high-${slot.wireName}',
        isExotic: false,
        setBonusKey: 'DecoyHighTotal',
        stats: _highTotalWrongStats(rng),
      ),
    );
  }

  if (target.exoticArmorHash != null && target.exoticSlot != null) {
    pieces.add(
      _piece(
        slot: target.exoticSlot!,
        itemHash: target.exoticArmorHash!,
        instanceId: 'near-ex-weak-${target.exoticArmorHash}',
        isExotic: true,
        stats: _weakPriorityStats(target, rng),
      ),
    );
  }

  if (target.hasStatConstraints) {
    for (final slot in EquipmentSlot.armorSlots) {
      if (slot == target.exoticSlot) continue;
      pieces.add(
        _piece(
          slot: slot,
          itemHash: 730000000 + slot.index,
          instanceId: 'near-constraint-bait-${slot.wireName}',
          isExotic: false,
          setBonusKey: 'ConstraintBait',
          stats: _constraintBaitStats(target, rng),
        ),
      );
    }
  }

  return pieces;
}

/// Parse [EquipmentSlot] from snapshot wire names (incl. class_item).
EquipmentSlot? creatorSlotFromSnapshot(String? wire) => _slotFromWire(wire);
