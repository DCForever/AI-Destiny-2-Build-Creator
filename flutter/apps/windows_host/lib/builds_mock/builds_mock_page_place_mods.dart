import 'package:destiny2_domain/destiny2_domain.dart';

import 'builds_mock_models.dart';

/// Fixed armor-slot wire order for Subclass / detail mod grids.
const kArmorModSlotWireOrder = <String>[
  'helmet',
  'arms',
  'chest',
  'legs',
  'class_item',
];

/// Display labels for [kArmorModSlotWireOrder] (Gauntlets = arms).
const kArmorModSlotLabels = <String, String>{
  'helmet': 'Helmet',
  'arms': 'Gauntlets',
  'chest': 'Chest',
  'legs': 'Legs',
  'class_item': 'Class Item',
  'general': 'General',
};

/// Slot wire for a [ModSlotCategory]-style catalog key (manifest JSON).
///
/// Returns a concrete armor wire for helmet/arms/chest/legs/classItem,
/// `general` for catalog general/tuning (legal on any piece — not a guess),
/// or null when the category is missing / unrecognized.
String? armorSlotWireFromModSlotCategory(String? categoryJson) {
  switch ((categoryJson ?? '').trim()) {
    case 'helmet':
      return 'helmet';
    case 'arms':
      return 'arms';
    case 'chest':
      return 'chest';
    case 'legs':
      return 'legs';
    case 'classItem':
      return 'class_item';
    case 'general':
    case 'tuning':
      return 'general';
    default:
      return null;
  }
}

/// Place DIM loadout mods under armor slots (Builds detail / Subclass tab).
///
/// Prefers offline catalog [slotCategoryByModHash] (manifest ModRecord
/// `plugCategoryIdentifier` → helmet/arms/chest/legs/class item). Hash misses
/// may resolve via [slotCategoryByModName] when the name uniquely maps to one
/// category. Catalog `general` / `tuning` land in the `general` group (honest
/// — those mods are not piece-locked). Only when slot data is truly absent do
/// we keep a `slot guessed` note; we never invent a piece slot as a default.
///
/// Prefer this over the legacy helper in `builds_mock_presentation.dart`.
({Map<String, List<String>> bySlot, List<String> unplaced}) placeDimMods({
  required List<CachedDimNamedHash> mods,
  required MockBuild build,
  Map<int, String> slotCategoryByModHash = const {},
  Map<String, String> slotCategoryByModName = const {},
}) {
  final bySlot = <String, List<String>>{
    'helmet': <String>[],
    'arms': <String>[],
    'chest': <String>[],
    'legs': <String>[],
    'class_item': <String>[],
    'general': <String>[],
  };
  final pieceBySlot = <String, String>{
    for (final s in build.slots)
      if (s.pieceName.trim().isNotEmpty)
        s.slot: s.pieceName.trim().toLowerCase(),
  };
  for (final mod in mods) {
    final name = mod.name.trim();
    if (name.isEmpty) continue;
    final placed = _placeOneMod(
      name: name,
      hash: mod.hash,
      slotCategoryByModHash: slotCategoryByModHash,
      slotCategoryByModName: slotCategoryByModName,
      pieceBySlot: pieceBySlot,
    );
    bySlot.putIfAbsent(placed.slot, () => <String>[]).add(placed.label);
  }
  // Always empty — kept for call-site compatibility; never populate Unplaced.
  return (bySlot: bySlot, unplaced: const <String>[]);
}

({String slot, String label}) _placeOneMod({
  required String name,
  required int hash,
  required Map<int, String> slotCategoryByModHash,
  required Map<String, String> slotCategoryByModName,
  required Map<String, String> pieceBySlot,
}) {
  final fromHash = armorSlotWireFromModSlotCategory(
    slotCategoryByModHash[hash]?.trim(),
  );
  if (fromHash != null) {
    return (slot: fromHash, label: name);
  }

  final fromName = armorSlotWireFromModSlotCategory(
    slotCategoryByModName[name.toLowerCase()]?.trim(),
  );
  if (fromName != null) {
    return (slot: fromName, label: name);
  }

  // No catalog slot: only mark guessed. Prefer a clear name cue for a piece
  // slot; otherwise keep the mod in General — never invent class_item.
  final guessedPiece =
      _guessArmorSlotFromModName(name.toLowerCase(), pieceBySlot);
  if (guessedPiece != null) {
    return (slot: guessedPiece, label: '$name (slot guessed)');
  }
  return (slot: 'general', label: '$name (slot guessed)');
}

String? _guessArmorSlotFromModName(
  String lower,
  Map<String, String> pieceBySlot,
) {
  if (lower.contains('helmet') || lower.contains('head')) return 'helmet';
  if (lower.contains('gauntlet') ||
      lower.contains('arms') ||
      lower.contains('gloves')) {
    return 'arms';
  }
  if (lower.contains('chest') || lower.contains('plate')) return 'chest';
  if (lower.contains('leg') || lower.contains('boot')) return 'legs';
  if (lower.contains('class item') ||
      lower.contains('bond') ||
      lower.contains('mark') ||
      lower.contains('cloak')) {
    return 'class_item';
  }
  for (final entry in pieceBySlot.entries) {
    if (lower.contains(entry.value)) return entry.key;
  }
  return null;
}
