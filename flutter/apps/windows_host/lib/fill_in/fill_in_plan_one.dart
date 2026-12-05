import 'dart:math';

import 'package:destiny2_domain/destiny2_domain.dart';
import 'package:destiny2_storage/destiny2_storage.dart';

import '../builds_mock/builds_mock_models.dart';
import 'fill_in_build_mapper.dart';
import 'fill_in_cache_loader.dart';
import 'fill_in_dialog.dart' show enforceAtMostOneExoticWeapon;
import 'fill_in_plan_stabilize.dart';

/// Headless plan for one build (match → substitutes → stabilize → exotic cap).
///
/// Reuses the same APIs as the Fill In dialog. Never writes stores or Bungie.
class FillInPlanOneResult {
  const FillInPlanOneResult({
    required this.build,
    required this.match,
    required this.diffs,
    required this.missing,
    required this.inventory,
  });

  final MockBuild build;
  final FillInBuildResult match;
  final List<FillInSlotDiff> diffs;
  final List<FillInSlotMatch> missing;
  final List<FillInInventoryItem> inventory;
}

/// Plan Fill In for a single [build] against DIM caches.
///
/// Returns null when caches are missing/unreadable.
Future<FillInPlanOneResult?> planFillInForBuild({
  required MockBuild build,
  required FillInCacheLoader loadCaches,
  FillInSavedBuildPlan? existingPlan,
  CachedDimLoadout? dimLoadout,
  GuardianClass guardianClass = GuardianClass.warlock,
  Random? random,
}) async {
  final loaded = await loadCaches();
  if (!loaded.isOk) return null;

  var working = enrichMockBuildFromDimLoadout(build, loadout: dimLoadout);
  final mapped = mapMockBuildForFillIn(
    build: working,
    inventory: loaded.items,
    guardianClass: guardianClass,
    dimLoadout: dimLoadout,
  );
  working = enrichMockBuildFromDimLoadout(working, loadout: dimLoadout);

  final report = matchFillIn(
    inventory: mapped.inventory,
    builds: [mapped.requirement],
  );
  final result = report.builds.single;
  final missing = [
    for (final slot in result.slots)
      if (!slot.isHeld) slot,
  ];

  FillInWeaponNeed? weaponNeed;
  final exoticWeaponNeed = fillInWeaponNeedForBuild(
    build: working,
    inventory: loaded.items,
  );
  if (exoticWeaponNeed != null &&
      missing.any((m) => m.slot == exoticWeaponNeed.slot)) {
    weaponNeed = exoticWeaponNeed;
  }

  final currentLabels = currentLabelsForFillInBuild(
    build: working,
    dimLoadout: dimLoadout,
  );

  var diffs = planFillInSubstitutes(
    match: result,
    requirement: mapped.requirement,
    inventory: mapped.inventory,
    currentLabels: currentLabels,
    weaponNeed: weaponNeed,
    random: random ?? Random(),
  );
  diffs = stabilizeFillInDiffsFromPlan(
    diffs: diffs,
    plan: existingPlan,
    inventory: mapped.inventory,
  );
  final preferExoticLabels = <String>{
    if (existingPlan != null)
      for (final r in existingPlan.rows)
        if ((r.state == 'proposed' || r.state == 'filled') &&
            r.itemName.trim().isNotEmpty)
          r.itemName.trim().toLowerCase(),
    if (existingPlan != null)
      for (final a in existingPlan.applied)
        if (a.label.trim().isNotEmpty) a.label.trim().toLowerCase(),
  };
  final exoticWeaponNeedSlots = {
    for (final s in mapped.requirement.slots)
      if (s.isExotic && _isWeaponSlot(s.slot)) s.slot,
  };
  diffs = enforceAtMostOneExoticWeapon(
    diffs: diffs,
    inventory: mapped.inventory,
    preferLabels: preferExoticLabels,
    exoticWeaponNeedSlots: exoticWeaponNeedSlots,
  );

  return FillInPlanOneResult(
    build: working,
    match: result,
    diffs: List<FillInSlotDiff>.unmodifiable(diffs),
    missing: List<FillInSlotMatch>.unmodifiable(missing),
    inventory: mapped.inventory,
  );
}

/// Per-slot current labels from DIM buckets + assignments (dialog parity).
Map<EquipmentSlot, String> currentLabelsForFillInBuild({
  required MockBuild build,
  CachedDimLoadout? dimLoadout,
}) {
  final labels = <EquipmentSlot, String>{};

  if (dimLoadout != null) {
    final pieces = extractFillInPiecesFromDimLoadout(dimLoadout);
    for (final entry in pieces.armorBySlot.entries) {
      labels[entry.key] = entry.value.name;
    }
    for (final entry in pieces.weaponsBySlot.entries) {
      labels[entry.key] = entry.value.name;
    }
  }

  for (final assignment in build.slots) {
    final slot = EquipmentSlot.tryParse(assignment.slot) ??
        _slotFromMockWire(assignment.slot);
    if (slot == null) continue;
    final name = assignment.pieceName.trim();
    if (name.isEmpty) continue;
    if (_isWeaponSlot(slot) && _isWirePlaceholderName(name)) continue;
    labels.putIfAbsent(slot, () => name);
  }

  final exoticArmor = build.exoticArmor.trim();
  if (exoticArmor.isNotEmpty) {
    var placedOnCombatSlot = false;
    for (final assignment in build.slots) {
      if (!assignment.isExoticSlot) continue;
      final slot = _slotFromMockWire(assignment.slot);
      if (slot != null && EquipmentSlot.armorSlots.contains(slot)) {
        labels.putIfAbsent(slot, () => exoticArmor);
        placedOnCombatSlot = true;
      }
    }
    if (!placedOnCombatSlot && dimLoadout != null) {
      final pieces = extractFillInPiecesFromDimLoadout(dimLoadout);
      if (pieces.exoticArmorSlot != null) {
        labels.putIfAbsent(pieces.exoticArmorSlot!, () => exoticArmor);
        placedOnCombatSlot = true;
      }
    }
    if (!placedOnCombatSlot) {
      labels.putIfAbsent(EquipmentSlot.exoticArmor, () => exoticArmor);
    }
  }

  return labels;
}

bool _isWeaponSlot(EquipmentSlot slot) {
  return EquipmentSlot.weaponSlots.contains(slot) ||
      slot == EquipmentSlot.exoticWeapon;
}

bool _isWirePlaceholderName(String label) {
  final lower = label.trim().toLowerCase();
  for (final slot in EquipmentSlot.values) {
    if (slot.wireName == lower) return true;
  }
  return false;
}

EquipmentSlot? _slotFromMockWire(String wire) {
  switch (wire) {
    case 'helmet':
      return EquipmentSlot.helmet;
    case 'arms':
      return EquipmentSlot.arms;
    case 'chest':
      return EquipmentSlot.chest;
    case 'legs':
      return EquipmentSlot.legs;
    case 'class_item':
      return EquipmentSlot.classItem;
    default:
      return EquipmentSlot.tryParse(wire);
  }
}
