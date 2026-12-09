import 'worn_item_identity.dart';

/// Element labels used by matrix / warlockSubclassLabel.
const Set<String> kSubclassElementLabels = {
  'Solar',
  'Arc',
  'Void',
  'Stasis',
  'Strand',
  'Prismatic',
};

/// Warlock subclass item display name → element (when catalog names them).
const Map<String, String> kWarlockSubclassItemNameToElement = {
  'dawnblade': 'Solar',
  'stormcaller': 'Arc',
  'voidwalker': 'Void',
  'shadebinder': 'Stasis',
  'broodweaver': 'Strand',
  'prismatic warlock': 'Prismatic',
  'prismatic': 'Prismatic',
};

/// Resolve a worn/saved subclass identity to an element label, or null.
///
/// Prefer an explicit element name, then Warlock subclass item names, then
/// [hashToElement] (typically DIM `CachedDimSubclass.hash` → `name`).
String? resolveSubclassElementLabel(
  WornItemIdentity id, {
  Map<int, String> hashToElement = const {},
}) {
  final raw = (id.name ?? '').trim();
  if (raw.isNotEmpty) {
    for (final label in kSubclassElementLabels) {
      if (raw.toLowerCase() == label.toLowerCase()) return label;
    }
    final fromItem = kWarlockSubclassItemNameToElement[raw.toLowerCase()];
    if (fromItem != null) return fromItem;
  }
  final hash = id.itemHash;
  if (hash != null && hash != 0) {
    final mapped = hashToElement[hash]?.trim();
    if (mapped != null && mapped.isNotEmpty) {
      for (final label in kSubclassElementLabels) {
        if (mapped.toLowerCase() == label.toLowerCase()) return label;
      }
      final fromItem = kWarlockSubclassItemNameToElement[mapped.toLowerCase()];
      if (fromItem != null) return fromItem;
      // DIM stores element display name on subclass.name.
      return mapped;
    }
  }
  return null;
}

/// Element-normalized subclass identity for same-build compares.
///
/// Returns null when [id] is non-empty but cannot be mapped to an element
/// (caller must not treat that worn state as matching a saved element build).
WornItemIdentity? subclassIdentityForMatch(
  WornItemIdentity id, {
  Map<int, String> hashToElement = const {},
}) {
  if (id.isEmpty) return const WornItemIdentity();
  final label = resolveSubclassElementLabel(id, hashToElement: hashToElement);
  if (label == null) return null;
  return WornItemIdentity(
    itemHash: id.itemHash,
    name: label,
  );
}
