import 'package:destiny2_domain/destiny2_domain.dart';
import 'package:destiny2_storage/destiny2_storage.dart';

import '../../builds_mock/builds_mock_models.dart';
import 'saved_build_fingerprint.dart';
import 'subclass_element.dart';
import 'worn_item_identity.dart';

/// Armor / weapon slot wire names used by the Apply backup fingerprint.
const List<String> kWornArmorSlots = [
  'helmet',
  'arms',
  'chest',
  'legs',
  'class_item',
];

const List<String> kWornWeaponSlots = ['kinetic', 'energy', 'power'];

/// Character worn state for same-build checks (armor, weapons, subclass,
/// fragments). [mods] may be stored for display but are ignored when matching.
class WornLoadout {
  const WornLoadout({
    this.armor = const {},
    this.weapons = const {},
    this.subclass = const WornItemIdentity(),
    this.fragments = const [],
    this.mods = const [],
    this.aspects = const [],
  });

  /// Slot wire → equipped piece (missing key = empty slot).
  final Map<String, WornItemIdentity> armor;
  final Map<String, WornItemIdentity> weapons;
  final WornItemIdentity subclass;
  final List<WornItemIdentity> fragments;
  final List<WornItemIdentity> mods;
  final List<WornItemIdentity> aspects;

  WornItemIdentity armorSlot(String slot) =>
      armor[slot] ?? const WornItemIdentity();

  WornItemIdentity weaponSlot(String slot) =>
      weapons[slot] ?? const WornItemIdentity();

  /// Same-build rule: armor, weapons, subclass, fragments. Mods ignored.
  bool matchesSameBuild(WornLoadout other) {
    for (final slot in kWornArmorSlots) {
      if (!armorSlot(slot).matches(other.armorSlot(slot))) return false;
    }
    for (final slot in kWornWeaponSlots) {
      if (!weaponSlot(slot).matches(other.weaponSlot(slot))) return false;
    }
    if (!subclass.matches(other.subclass)) return false;
    return identitySetsMatch(fragments, other.fragments);
  }

  Map<String, dynamic> toJson() => <String, dynamic>{
        'armor': <String, dynamic>{
          for (final slot in kWornArmorSlots)
            if (!armorSlot(slot).isEmpty) slot: armorSlot(slot).toJson(),
        },
        'weapons': <String, dynamic>{
          for (final slot in kWornWeaponSlots)
            if (!weaponSlot(slot).isEmpty) slot: weaponSlot(slot).toJson(),
        },
        'subclass': subclass.toJson(),
        'fragments': [for (final f in fragments) f.toJson()],
        'mods': [for (final m in mods) m.toJson()],
        'aspects': [for (final a in aspects) a.toJson()],
      };

  factory WornLoadout.fromJson(Map<String, dynamic> json) {
    Map<String, WornItemIdentity> parseSlots(Object? raw) {
      if (raw is! Map) return const {};
      final out = <String, WornItemIdentity>{};
      for (final e in raw.entries) {
        final key = e.key.toString();
        final value = e.value;
        if (value is Map<String, dynamic>) {
          out[key] = WornItemIdentity.fromJson(value);
        } else if (value is Map) {
          out[key] = WornItemIdentity.fromJson(
            value.map((k, v) => MapEntry(k.toString(), v)),
          );
        }
      }
      return out;
    }

    List<WornItemIdentity> parseList(Object? raw) {
      if (raw is! List) return const [];
      return [
        for (final e in raw)
          if (e is Map<String, dynamic>)
            WornItemIdentity.fromJson(e)
          else if (e is Map)
            WornItemIdentity.fromJson(
              e.map((k, v) => MapEntry(k.toString(), v)),
            )
          else if (e is String)
            WornItemIdentity.fromName(e),
      ];
    }

    final subclassRaw = json['subclass'];
    return WornLoadout(
      armor: parseSlots(json['armor']),
      weapons: parseSlots(json['weapons']),
      subclass: subclassRaw is Map<String, dynamic>
          ? WornItemIdentity.fromJson(subclassRaw)
          : subclassRaw is Map
              ? WornItemIdentity.fromJson(
                  subclassRaw.map((k, v) => MapEntry(k.toString(), v)),
                )
              : subclassRaw is String
                  ? WornItemIdentity.fromName(subclassRaw)
                  : const WornItemIdentity(),
      fragments: parseList(json['fragments']),
      mods: parseList(json['mods']),
      aspects: parseList(json['aspects']),
    );
  }
}

/// Fragment set equality via [WornItemIdentity.matches] (hash still matches
/// when one side also has a name). Order does not matter.
bool identitySetsMatch(
  List<WornItemIdentity> a,
  List<WornItemIdentity> b,
) {
  final left = [for (final i in a) if (!i.isEmpty) i];
  final right = [for (final i in b) if (!i.isEmpty) i];
  if (left.length != right.length) return false;
  final used = <int>{};
  for (final item in left) {
    var found = false;
    for (var i = 0; i < right.length; i++) {
      if (used.contains(i)) continue;
      if (item.matches(right[i])) {
        used.add(i);
        found = true;
        break;
      }
    }
    if (!found) return false;
  }
  return true;
}

/// Map DIM / matrix weapon slot wire → worn weapon slot.
String? wornWeaponSlotFromBuildWire(String? wire) {
  switch ((wire ?? '').trim().toLowerCase()) {
    case 'primary':
    case 'kinetic':
      return 'kinetic';
    case 'special':
    case 'energy':
      return 'energy';
    case 'heavy':
    case 'power':
      return 'power';
    default:
      return null;
  }
}

/// Fingerprint a saved [MockBuild] from its own slots only (no Fill In / DIM).
///
/// Prefer [wornLoadoutFromSavedBuild] for the live Apply path. Returns an empty
/// armor map when [build.slots] has no armor (matrix-shaped) — that is not a
/// proven match; [findMatchingSavedBuild] skips null fingerprints.
WornLoadout wornLoadoutFromMockBuild(MockBuild build) {
  return wornLoadoutFromSavedBuild(build: build) ??
      WornLoadout(
        subclass: WornItemIdentity.fromName(
          build.subclass.trim().isEmpty ? null : build.subclass.trim(),
        ),
        fragments: [
          for (final f in build.fragmentNames)
            if (f.trim().isNotEmpty) WornItemIdentity.fromName(f),
        ],
        mods: [
          for (final m in build.modNames)
            if (m.trim().isNotEmpty) WornItemIdentity.fromName(m),
        ],
        aspects: [
          for (final a in build.aspectNames)
            if (a.trim().isNotEmpty) WornItemIdentity.fromName(a),
        ],
      );
}

/// Normalize [worn] subclass to an element label when possible.
///
/// Returns null when the worn subclass is non-empty but cannot be mapped —
/// callers must not treat that as matching a saved element build (except
/// hash-equal auto-backup [WornLoadout]s compared separately).
WornLoadout? wornLoadoutWithResolvedSubclass(
  WornLoadout worn, {
  Map<int, String> subclassHashToElement = const {},
}) {
  final resolved = subclassIdentityForMatch(
    worn.subclass,
    hashToElement: subclassHashToElement,
  );
  if (resolved == null) return null;
  return WornLoadout(
    armor: worn.armor,
    weapons: worn.weapons,
    subclass: resolved,
    fragments: worn.fragments,
    mods: worn.mods,
    aspects: worn.aspects,
  );
}

/// First saved build (including auto-backups) that matches [worn], else null.
///
/// Auto-backups match against stored [WornLoadout] hashes via
/// [autoBackupWornByBuildId]. Matrix builds use Fill In / DIM slotted gear.
MockBuild? findMatchingSavedBuild({
  required WornLoadout worn,
  required Iterable<MockBuild> savedBuilds,
  Map<String, FillInSavedBuildPlan> fillInPlans = const {},
  CachedDimLoadout? Function(MockBuild build)? dimLoadoutFor,
  Map<String, WornLoadout> autoBackupWornByBuildId = const {},
  Map<int, String> subclassHashToElement = const {},
  Map<int, String> catalogSlotByHash = const {},
  Map<int, int> manifestBucketByHash = const {},
  Set<int> fragmentPlugHashes = const {},
  Set<String> fragmentPlugNames = const {},
}) {
  for (final build in savedBuilds) {
    final stored = autoBackupWornByBuildId[build.id];
    if (stored != null) {
      if (worn.matchesSameBuild(stored)) return build;
      continue;
    }

    final fingerprint = wornLoadoutFromSavedBuild(
      build: build,
      fillInPlan: fillInPlans[build.id],
      dimLoadout: dimLoadoutFor?.call(build),
      subclassHashToElement: subclassHashToElement,
      catalogSlotByHash: catalogSlotByHash,
      manifestBucketByHash: manifestBucketByHash,
      fragmentPlugHashes: fragmentPlugHashes,
      fragmentPlugNames: fragmentPlugNames,
    );
    if (fingerprint == null) continue;

    final resolvedWorn = wornLoadoutWithResolvedSubclass(
      worn,
      subclassHashToElement: subclassHashToElement,
    );
    if (resolvedWorn == null) continue;
    if (resolvedWorn.matchesSameBuild(fingerprint)) return build;
  }
  return null;
}
