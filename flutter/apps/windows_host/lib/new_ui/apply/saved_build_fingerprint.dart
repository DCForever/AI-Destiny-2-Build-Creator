import 'package:destiny2_domain/destiny2_domain.dart';
import 'package:destiny2_storage/destiny2_storage.dart';

import '../../builds_mock/builds_mock_models.dart';
import 'subclass_element.dart';
import 'worn_item_identity.dart';
import 'worn_loadout.dart';
import 'worn_loadout_reader.dart';

/// Map catalog weapon `slot` labels (Kinetic / Energy / Power) → worn wires.
String? wornWeaponSlotFromCatalogSlot(String? catalogSlot) {
  switch ((catalogSlot ?? '').trim().toLowerCase()) {
    case 'kinetic':
    case 'primary':
      return 'kinetic';
    case 'energy':
    case 'special':
      return 'energy';
    case 'power':
    case 'heavy':
      return 'power';
    default:
      return null;
  }
}

/// Combat armor/weapon buckets only — never subclass, ghost, ship, etc.
String? wornSlotFromEquipmentBucket(int? bucketHash) {
  if (bucketHash == null || bucketHash == 0) return null;
  return kWornArmorBucketToSlot[bucketHash] ??
      kWornWeaponBucketToSlot[bucketHash];
}

/// Build hash → `inventory.bucketTypeHash` for combat slots from a raw
/// DestinyInventoryItemDefinition table (string keys).
Map<int, int> manifestEquipmentBucketsFromRawTable(
  Map<String, dynamic> table,
) {
  final out = <int, int>{};
  for (final entry in table.entries) {
    final hash = int.tryParse(entry.key);
    if (hash == null || hash == 0) continue;
    final raw = entry.value;
    if (raw is! Map) continue;
    final inventory = raw['inventory'];
    if (inventory is! Map) continue;
    final bucketRaw = inventory['bucketTypeHash'];
    if (bucketRaw is! num) continue;
    final bucket = bucketRaw.toInt();
    if (wornSlotFromEquipmentBucket(bucket) == null) continue;
    out[hash] = bucket;
  }
  return out;
}

/// New-UI-only DIM itemType → worn slot wire (never edits domain Fill In).
///
/// Compiled DIM uses `Warlock Bond` / `Festival Mask` and weapon categories
/// that [equipmentSlotFromDimItemType] does not map. Prefer manifest
/// [manifestBucketByHash] over [catalogSlotByHash]. Never guess from the
/// weapon category name.
String? dimItemTypeToWornWire(
  CachedDimItem item, {
  Map<int, String> catalogSlotByHash = const {},
  Map<int, int> manifestBucketByHash = const {},
}) {
  final fromDomain = equipmentSlotFromDimItemType(item.itemType);
  if (fromDomain != null) return fromDomain.wireName;

  final type = item.itemType.trim().toLowerCase();
  if (type == 'warlock bond' ||
      type == 'hunter cloak' ||
      type == 'titan mark') {
    return 'class_item';
  }
  if (type == 'festival mask') return 'helmet';

  final fromBucket =
      wornSlotFromEquipmentBucket(manifestBucketByHash[item.hash]);
  if (fromBucket != null) return fromBucket;

  final catalogSlot = catalogSlotByHash[item.hash];
  return wornWeaponSlotFromCatalogSlot(catalogSlot);
}

/// True when a DIM subclass plug is a fragment for the new-UI fingerprint.
///
/// When [fragmentPlugHashes] / [fragmentPlugNames] are available (same rule as
/// the worn reader), match by hash or name. When both sets are empty, fall
/// back to Destiny fragment name prefixes or `Empty Fragment Socket`. Never
/// use plug list order (Stasis / Prismatic break the old index-7 split).
bool dimSubclassPlugIsFragment(
  CachedDimNamedHash plug, {
  Set<int> fragmentPlugHashes = const {},
  Set<String> fragmentPlugNames = const {},
}) {
  final name = plug.name.trim();
  final hash = plug.hash;
  final catalogAvailable =
      fragmentPlugHashes.isNotEmpty || fragmentPlugNames.isNotEmpty;
  if (catalogAvailable) {
    if (hash != 0 && fragmentPlugHashes.contains(hash)) return true;
    if (name.isEmpty) return false;
    final lower = name.toLowerCase();
    for (final n in fragmentPlugNames) {
      if (n.trim().toLowerCase() == lower) return true;
    }
    return false;
  }
  if (name.isEmpty) return false;
  final lower = name.toLowerCase();
  if (lower == 'empty fragment socket') return true;
  const prefixes = <String>[
    'ember of ',
    'echo of ',
    'spark of ',
    'whisper of ',
    'thread of ',
    'facet of ',
  ];
  for (final prefix in prefixes) {
    if (lower.startsWith(prefix)) return true;
  }
  return false;
}

/// Build a same-build fingerprint from slotted gear the app already has.
///
/// Source order per slot: build.slots → Fill In plan applied/rows → matched
/// DIM loadout items. Weapons are never filled from unslotted
/// `usesWeaponNames` list order. Returns null when no armor data exists in
/// any source (not a proven match — show the backup prompt).
WornLoadout? wornLoadoutFromSavedBuild({
  required MockBuild build,
  FillInSavedBuildPlan? fillInPlan,
  CachedDimLoadout? dimLoadout,
  Map<int, String> subclassHashToElement = const {},
  Map<int, String> catalogSlotByHash = const {},
  Map<int, int> manifestBucketByHash = const {},
  Set<int> fragmentPlugHashes = const {},
  Set<String> fragmentPlugNames = const {},
}) {
  final armor = <String, WornItemIdentity>{};
  final weapons = <String, WornItemIdentity>{};

  _fillArmorFromBuildSlots(build, armor);
  _fillWeaponsFromBuildSlots(build, weapons);
  // Exotic weapon + exoticWeaponSlot is an explicit slot assignment. Never fill
  // remaining weapon slots from unslotted usesWeaponNames list order.
  _fillExoticWeaponField(build, weapons);

  if (fillInPlan != null) {
    _fillFromFillInPlan(fillInPlan, armor: armor, weapons: weapons);
  }
  if (dimLoadout != null) {
    _fillFromDimLoadout(
      dimLoadout,
      armor: armor,
      weapons: weapons,
      catalogSlotByHash: catalogSlotByHash,
      manifestBucketByHash: manifestBucketByHash,
    );
  }

  final hasArmor = armor.values.any((id) => !id.isEmpty);
  if (!hasArmor) return null;

  final fragments = _fragmentsForSavedBuild(
    build,
    dimLoadout,
    fragmentPlugHashes: fragmentPlugHashes,
    fragmentPlugNames: fragmentPlugNames,
  );
  final mods = [
    for (final m in build.modNames)
      if (m.trim().isNotEmpty) WornItemIdentity.fromName(m),
  ];
  final aspects = [
    for (final a in build.aspectNames)
      if (a.trim().isNotEmpty) WornItemIdentity.fromName(a),
  ];

  final subclass = _subclassForSavedBuild(
    build: build,
    dimLoadout: dimLoadout,
    subclassHashToElement: subclassHashToElement,
  );

  return WornLoadout(
    armor: Map<String, WornItemIdentity>.unmodifiable(armor),
    weapons: Map<String, WornItemIdentity>.unmodifiable(weapons),
    subclass: subclass,
    fragments: List<WornItemIdentity>.unmodifiable(fragments),
    mods: List<WornItemIdentity>.unmodifiable(mods),
    aspects: List<WornItemIdentity>.unmodifiable(aspects),
  );
}

void _fillArmorFromBuildSlots(
  MockBuild build,
  Map<String, WornItemIdentity> armor,
) {
  for (final slot in build.slots) {
    final wire = slot.slot.trim();
    if (!kWornArmorSlots.contains(wire)) continue;
    if (armor.containsKey(wire) && !armor[wire]!.isEmpty) continue;
    final name = slot.pieceName.trim();
    if (name.isEmpty) continue;
    armor[wire] = WornItemIdentity.fromName(name);
  }
}

void _fillWeaponsFromBuildSlots(
  MockBuild build,
  Map<String, WornItemIdentity> weapons,
) {
  for (final slot in build.slots) {
    final wornSlot = wornWeaponSlotFromBuildWire(slot.slot);
    if (wornSlot == null) continue;
    if (weapons.containsKey(wornSlot) && !weapons[wornSlot]!.isEmpty) continue;
    final name = slot.pieceName.trim();
    if (name.isEmpty) continue;
    weapons[wornSlot] = WornItemIdentity.fromName(name);
  }
}

void _fillExoticWeaponField(
  MockBuild build,
  Map<String, WornItemIdentity> weapons,
) {
  final exotic = build.exoticWeapon.trim();
  if (exotic.isEmpty) return;
  final wornSlot = wornWeaponSlotFromBuildWire(build.exoticWeaponSlot);
  if (wornSlot == null) return;
  if (weapons.containsKey(wornSlot) && !weapons[wornSlot]!.isEmpty) return;
  weapons[wornSlot] = WornItemIdentity.fromName(exotic);
}

void _fillFromFillInPlan(
  FillInSavedBuildPlan plan, {
  required Map<String, WornItemIdentity> armor,
  required Map<String, WornItemIdentity> weapons,
}) {
  for (final a in plan.applied) {
    _putSlottedIdentity(
      wire: a.slotWire,
      name: a.label,
      itemHash: a.itemHash,
      armor: armor,
      weapons: weapons,
    );
  }
  for (final row in plan.rows) {
    final state = row.state.trim().toLowerCase();
    if (state == 'missing') continue;
    final name = row.itemName.trim();
    if (name.isEmpty) continue;
    _putSlottedIdentity(
      wire: row.slotWire,
      name: name,
      itemHash: null,
      armor: armor,
      weapons: weapons,
    );
  }
}

void _fillFromDimLoadout(
  CachedDimLoadout loadout, {
  required Map<String, WornItemIdentity> armor,
  required Map<String, WornItemIdentity> weapons,
  Map<int, String> catalogSlotByHash = const {},
  Map<int, int> manifestBucketByHash = const {},
}) {
  for (final item in loadout.items) {
    final wire = dimItemTypeToWornWire(
      item,
      catalogSlotByHash: catalogSlotByHash,
      manifestBucketByHash: manifestBucketByHash,
    );
    if (wire == null) continue;
    final name = item.name.trim();
    if (name.isEmpty && item.hash == 0) continue;
    _putSlottedIdentity(
      wire: wire,
      name: name,
      itemHash: item.hash == 0 ? null : item.hash,
      armor: armor,
      weapons: weapons,
    );
  }
}

void _putSlottedIdentity({
  required String wire,
  required String name,
  required int? itemHash,
  required Map<String, WornItemIdentity> armor,
  required Map<String, WornItemIdentity> weapons,
}) {
  final trimmed = wire.trim();
  if (kWornArmorSlots.contains(trimmed)) {
    if (armor.containsKey(trimmed) && !armor[trimmed]!.isEmpty) return;
    final id = WornItemIdentity(
      itemHash: itemHash,
      name: name.trim().isEmpty ? null : name.trim(),
    );
    if (!id.isEmpty) armor[trimmed] = id;
    return;
  }
  final weaponSlot = wornWeaponSlotFromBuildWire(trimmed);
  if (weaponSlot == null) return;
  if (weapons.containsKey(weaponSlot) && !weapons[weaponSlot]!.isEmpty) return;
  final id = WornItemIdentity(
    itemHash: itemHash,
    name: name.trim().isEmpty ? null : name.trim(),
  );
  if (!id.isEmpty) weapons[weaponSlot] = id;
}

List<WornItemIdentity> _fragmentsForSavedBuild(
  MockBuild build,
  CachedDimLoadout? dimLoadout, {
  Set<int> fragmentPlugHashes = const {},
  Set<String> fragmentPlugNames = const {},
}) {
  if (build.fragmentNames.isNotEmpty) {
    return [
      for (final f in build.fragmentNames)
        if (f.trim().isNotEmpty) WornItemIdentity.fromName(f),
    ];
  }
  if (dimLoadout == null) return const [];
  return [
    for (final p in dimLoadout.subclassPlugs)
      if (dimSubclassPlugIsFragment(
        p,
        fragmentPlugHashes: fragmentPlugHashes,
        fragmentPlugNames: fragmentPlugNames,
      ))
        WornItemIdentity(
          itemHash: p.hash == 0 ? null : p.hash,
          name: p.name.trim().isEmpty ? null : p.name.trim(),
        ),
  ];
}

WornItemIdentity _subclassForSavedBuild({
  required MockBuild build,
  CachedDimLoadout? dimLoadout,
  Map<int, String> subclassHashToElement = const {},
}) {
  // Keep a saved label only when it resolves to an element (or Warlock
  // subclass item name). Placeholders like "not stated" fall through to DIM.
  final fromBuild = build.subclass.trim();
  if (fromBuild.isNotEmpty) {
    final mapped = subclassIdentityForMatch(
      WornItemIdentity.fromName(fromBuild),
      hashToElement: subclassHashToElement,
    );
    if (mapped != null) return mapped;
  }
  final dimSub = dimLoadout?.subclass;
  if (dimSub != null) {
    final mapped = subclassIdentityForMatch(
      WornItemIdentity(
        itemHash: dimSub.hash == 0 ? null : dimSub.hash,
        name: dimSub.name.trim().isEmpty ? null : dimSub.name.trim(),
      ),
      hashToElement: {
        ...subclassHashToElement,
        if (dimSub.hash != 0 && dimSub.name.trim().isNotEmpty)
          dimSub.hash: dimSub.name.trim(),
      },
    );
    if (mapped != null) return mapped;
  }
  return const WornItemIdentity();
}

/// Collect DIM subclass hash → element name for live worn mapping.
Map<int, String> subclassHashToElementFromDimLoadouts(
  Iterable<CachedDimLoadout?> loadouts,
) {
  final out = <int, String>{};
  for (final loadout in loadouts) {
    final sub = loadout?.subclass;
    if (sub == null || sub.hash == 0) continue;
    final name = sub.name.trim();
    if (name.isEmpty) continue;
    out[sub.hash] = name;
  }
  return out;
}
