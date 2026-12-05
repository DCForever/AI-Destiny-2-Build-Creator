/// Deterministic synthetic Warlock armor pool for the creator benchmark.
///
/// No checked-in realistic inventory fixture covers the full S27/S28 exotic +
/// set surface area, so each target gets a seeded pool that always includes a
/// satisfying kit (locked exotic when present + set-goal pieces) plus decoys.
library;

import '../models/equipment.dart';
import '../models/optimizer.dart';
import '../models/soft_stats.dart';
import 'creator_benchmark_types.dart';

/// Tiny deterministic LCG (no dart:math dependency beyond ints).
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

Map<ArmorStatName, int> _baseStats(_SeededRng rng, {int boost = 0}) {
  final out = <ArmorStatName, int>{};
  for (final name in ArmorStatName.all) {
    out[name] = 10 + rng.nextInt(8) + boost;
  }
  return out;
}

Map<ArmorStatName, int> _priorityStats(
  List<ArmorStatName> priorities,
  _SeededRng rng, {
  required int topBoost,
  Map<ArmorStatName, int> constraintMins = const {},
}) {
  final out = _baseStats(rng, boost: 2);
  for (var i = 0; i < priorities.length; i++) {
    final boost = topBoost - (i * 4);
    if (boost <= 0) break;
    out[priorities[i]] = (out[priorities[i]] ?? 10) + boost;
  }
  // Guarantee a five-piece kit can clear creator statConstraints (split mins).
  if (constraintMins.isNotEmpty) {
    for (final e in constraintMins.entries) {
      final perPiece = (e.value / 5).ceil() + 2;
      if ((out[e.key] ?? 0) < perPiece) out[e.key] = perPiece;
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
    statValues: Map<ArmorStatName, int>.from(stats),
  );
}

/// Build a per-target synthetic inventory that always contains a valid kit.
List<CandidatePiece> syntheticPoolForCreatorTarget(
  CreatorBenchmarkTarget target, {
  int seed = 35,
}) {
  final rng = _SeededRng(seed ^ target.dimId.hashCode ^ target.name.hashCode);
  final pieces = <CandidatePiece>[];
  final usedSlots = <EquipmentSlot>{};

  // 1) Locked exotic (when present) — strong on priorities.
  if (target.exoticArmorHash != null && target.exoticSlot != null) {
    pieces.add(
      _piece(
        slot: target.exoticSlot!,
        itemHash: target.exoticArmorHash!,
        instanceId: 'ex-${target.exoticArmorHash}',
        isExotic: true,
        stats: _priorityStats(
          target.statPriorities,
          rng,
          topBoost: 40,
          constraintMins: target.statConstraints,
        ),
      ),
    );
    usedSlots.add(target.exoticSlot!);
  }

  // 2) Satisfying set pieces from the creator loadout (skip exotic slot).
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
      if (usedSlots.contains(p.slot)) continue;
      if (placed >= goal.minPieces) break;
      pieces.add(
        _piece(
          slot: p.slot,
          itemHash: p.hash,
          instanceId: 'set-${goal.setBonusKey}-${p.slot.wireName}-${p.hash}',
          isExotic: false,
          setBonusKey: goal.setBonusKey,
          stats: _priorityStats(
            target.statPriorities,
            rng,
            topBoost: 36,
            constraintMins: target.statConstraints,
          ),
        ),
      );
      usedSlots.add(p.slot);
      placed += 1;
    }
    // Pad with synthetic hashes if creator pieces collided with exotic slot.
    var pad = 0;
    for (final slot in EquipmentSlot.armorSlots) {
      if (placed >= goal.minPieces) break;
      if (usedSlots.contains(slot)) continue;
      final hash = 900000000 + goal.setBonusKey.hashCode.abs() % 100000 + pad;
      pieces.add(
        _piece(
          slot: slot,
          itemHash: hash,
          instanceId: 'setpad-${goal.setBonusKey}-${slot.wireName}',
          isExotic: false,
          setBonusKey: goal.setBonusKey,
          stats: _priorityStats(
            target.statPriorities,
            rng,
            topBoost: 34,
            constraintMins: target.statConstraints,
          ),
        ),
      );
      usedSlots.add(slot);
      placed += 1;
      pad += 1;
    }
  }

  // 3) Fill remaining slots so a complete kit always exists.
  for (final slot in EquipmentSlot.armorSlots) {
    if (usedSlots.contains(slot)) continue;
    pieces.add(
      _piece(
        slot: slot,
        itemHash: 800000000 + slot.index,
        instanceId: 'fill-${slot.wireName}',
        isExotic: false,
        setBonusKey: 'FillerSet',
        stats: _priorityStats(
          target.statPriorities,
          rng,
          topBoost: 30,
          constraintMins: target.statConstraints,
        ),
      ),
    );
    usedSlots.add(slot);
  }

  // 4) Decys: weak alternate pieces in every slot (forces ranking choices).
  for (final slot in EquipmentSlot.armorSlots) {
    for (var i = 0; i < 2; i++) {
      pieces.add(
        _piece(
          slot: slot,
          itemHash: 700000000 + slot.index * 10 + i,
          instanceId: 'decoy-${slot.wireName}-$i',
          isExotic: false,
          setBonusKey: i == 0 ? 'DecoyA' : 'DecoyB',
          stats: _baseStats(rng, boost: 0),
        ),
      );
    }
  }

  // 5) Alternate exotic decoy in a different slot (must not win when locked).
  if (target.exoticArmorHash != null) {
    final altSlot = EquipmentSlot.armorSlots.firstWhere(
      (s) => s != target.exoticSlot,
      orElse: () => EquipmentSlot.helmet,
    );
    pieces.add(
      _piece(
        slot: altSlot,
        itemHash: target.exoticArmorHash! ^ 0x55aa,
        instanceId: 'ex-decoy-${target.exoticArmorHash}',
        isExotic: true,
        stats: _baseStats(rng, boost: 50),
      ),
    );
  }

  return pieces;
}

/// Parse [EquipmentSlot] from snapshot wire names (incl. class_item).
EquipmentSlot? creatorSlotFromSnapshot(String? wire) => _slotFromWire(wire);
