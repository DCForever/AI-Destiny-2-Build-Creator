import '../../builds_mock/builds_mock_models.dart';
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
    return _identitySetsEqual(fragments, other.fragments);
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

bool _identitySetsEqual(
  List<WornItemIdentity> a,
  List<WornItemIdentity> b,
) {
  final ka = <String>{
    for (final i in a)
      if (i.matchKey.isNotEmpty) i.matchKey,
  };
  final kb = <String>{
    for (final i in b)
      if (i.matchKey.isNotEmpty) i.matchKey,
  };
  if (ka.length != kb.length) return false;
  return ka.containsAll(kb);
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

/// Fingerprint a saved [MockBuild] for same-build comparison vs worn gear.
WornLoadout wornLoadoutFromMockBuild(MockBuild build) {
  final armor = <String, WornItemIdentity>{};
  for (final slot in build.slots) {
    final wire = slot.slot.trim();
    if (!kWornArmorSlots.contains(wire)) continue;
    final name = slot.pieceName.trim();
    if (name.isEmpty) continue;
    armor[wire] = WornItemIdentity.fromName(name);
  }

  final weapons = <String, WornItemIdentity>{};
  final exotic = build.exoticWeapon.trim();
  final exoticSlot =
      wornWeaponSlotFromBuildWire(build.exoticWeaponSlot) ?? 'kinetic';
  if (exotic.isNotEmpty) {
    weapons[exoticSlot] = WornItemIdentity.fromName(exotic);
  }
  final remaining = [
    for (final n in build.usesWeaponNames)
      if (n.trim().isNotEmpty && n.trim().toLowerCase() != exotic.toLowerCase())
        n.trim(),
  ];
  for (final slot in kWornWeaponSlots) {
    if (weapons.containsKey(slot)) continue;
    if (remaining.isEmpty) break;
    weapons[slot] = WornItemIdentity.fromName(remaining.removeAt(0));
  }

  final subclassName = build.subclass.trim();
  return WornLoadout(
    armor: armor,
    weapons: weapons,
    subclass: WornItemIdentity.fromName(
      subclassName.isEmpty ? null : subclassName,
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

/// First saved build (including auto-backups) that matches [worn], else null.
MockBuild? findMatchingSavedBuild({
  required WornLoadout worn,
  required Iterable<MockBuild> savedBuilds,
}) {
  for (final build in savedBuilds) {
    if (worn.matchesSameBuild(wornLoadoutFromMockBuild(build))) {
      return build;
    }
  }
  return null;
}
