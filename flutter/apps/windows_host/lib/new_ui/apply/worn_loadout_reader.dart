import 'package:destiny2_bungie/destiny2_bungie.dart';

import 'worn_item_identity.dart';
import 'worn_loadout.dart';

/// Visible when the equipped-gear profile read fails (fail closed).
const String kWornLoadoutReadFailedReason =
    'Could not read live inventory - try again';

/// Result of reading the character's currently equipped loadout.
class WornLoadoutReadResult {
  const WornLoadoutReadResult.ok(this.loadout) : error = null;

  const WornLoadoutReadResult.failed(this.error) : loadout = null;

  final WornLoadout? loadout;
  final String? error;

  bool get isOk => loadout != null && error == null;
}

const Map<int, String> kWornArmorBucketToSlot = {
  3448274439: 'helmet',
  3551918588: 'arms',
  14239492: 'chest',
  20886954: 'legs',
  1585787867: 'class_item',
};

const Map<int, String> kWornWeaponBucketToSlot = {
  1498876634: 'kinetic',
  2465295065: 'energy',
  953998645: 'power',
};

/// Reads equipped armor, weapons, subclass, and plugs via [BungieProfileClient].
///
/// This is a profile read only — no Bungie write, scope, or auth change.
Future<WornLoadoutReadResult> readWornLoadout({
  required BungieProfileClient profile,
  required String accessToken,
  required DestinyMembership membership,
  required String characterId,
  Map<int, String> nameByHash = const {},
  Map<int, String> plugNameByHash = const {},
  Set<int> fragmentPlugHashes = const {},
  Set<int> aspectPlugHashes = const {},
  Set<String> fragmentPlugNames = const {},
}) async {
  try {
    final parsed = await profile.getFullInventoryWithDiagnostics(
      accessToken,
      membership,
    );
    if (!parsed.diagnostics.inventorySectionsComplete ||
        parsed.items.isEmpty) {
      return const WornLoadoutReadResult.failed(kWornLoadoutReadFailedReason);
    }
    return WornLoadoutReadResult.ok(
      wornLoadoutFromEquippedItems(
        items: parsed.items,
        characterId: characterId,
        nameByHash: nameByHash,
        plugNameByHash: plugNameByHash,
        fragmentPlugHashes: fragmentPlugHashes,
        aspectPlugHashes: aspectPlugHashes,
        fragmentPlugNames: fragmentPlugNames,
      ),
    );
  } catch (_) {
    return const WornLoadoutReadResult.failed(kWornLoadoutReadFailedReason);
  }
}

/// Pure mapping from equipped inventory rows → [WornLoadout] (testable).
///
/// Subclass socket plugs are fragments only when the equipped plug hash is in
/// [fragmentPlugHashes] (catalog `itemTypeName == Fragment`) or the plug name
/// is in [fragmentPlugNames]. Aspects use [aspectPlugHashes]. Supers, abilities,
/// and other plugs are not counted as fragments.
WornLoadout wornLoadoutFromEquippedItems({
  required Iterable<RawInventoryItem> items,
  required String characterId,
  Map<int, String> nameByHash = const {},
  Map<int, String> plugNameByHash = const {},
  Set<int> fragmentPlugHashes = const {},
  Set<int> aspectPlugHashes = const {},
  Set<String> fragmentPlugNames = const {},
}) {
  final armor = <String, WornItemIdentity>{};
  final weapons = <String, WornItemIdentity>{};
  WornItemIdentity subclass = const WornItemIdentity();
  final fragments = <WornItemIdentity>[];
  final aspects = <WornItemIdentity>[];
  final mods = <WornItemIdentity>[];

  final fragmentNamesLower = {
    for (final n in fragmentPlugNames)
      if (n.trim().isNotEmpty) n.trim().toLowerCase(),
  };

  for (final item in items) {
    if (item.location != 'equipped') continue;
    if (item.characterId != characterId) continue;

    final armorSlot = kWornArmorBucketToSlot[item.bucketHash];
    if (armorSlot != null) {
      armor[armorSlot] = _identityForItem(item, nameByHash);
      for (final sock in item.socketCapture ?? const <RawSocketCapture>[]) {
        if (sock.equippedPlugHash == 0) continue;
        mods.add(
          WornItemIdentity(
            itemHash: sock.equippedPlugHash,
            name: plugNameByHash[sock.equippedPlugHash],
          ),
        );
      }
      continue;
    }

    final weaponSlot = kWornWeaponBucketToSlot[item.bucketHash];
    if (weaponSlot != null) {
      weapons[weaponSlot] = _identityForItem(item, nameByHash);
      continue;
    }

    if (item.bucketHash == kSubclassBucketHash) {
      subclass = _identityForItem(item, nameByHash);
      for (final sock in item.socketCapture ?? const <RawSocketCapture>[]) {
        if (sock.equippedPlugHash == 0) continue;
        final plugHash = sock.equippedPlugHash;
        final plugName = plugNameByHash[plugHash]?.trim();
        final id = WornItemIdentity(
          itemHash: plugHash,
          name: (plugName != null && plugName.isNotEmpty) ? plugName : null,
        );
        final nameKey = (id.name ?? '').trim().toLowerCase();
        final isFragment = fragmentPlugHashes.contains(plugHash) ||
            (nameKey.isNotEmpty && fragmentNamesLower.contains(nameKey));
        if (isFragment) {
          fragments.add(id);
          continue;
        }
        if (aspectPlugHashes.contains(plugHash)) {
          aspects.add(id);
        }
      }
    }
  }

  return WornLoadout(
    armor: armor,
    weapons: weapons,
    subclass: subclass,
    fragments: List<WornItemIdentity>.unmodifiable(fragments),
    mods: List<WornItemIdentity>.unmodifiable(mods),
    aspects: List<WornItemIdentity>.unmodifiable(aspects),
  );
}

WornItemIdentity _identityForItem(
  RawInventoryItem item,
  Map<int, String> nameByHash,
) {
  final fromCatalog = nameByHash[item.itemHash]?.trim();
  return WornItemIdentity(
    itemHash: item.itemHash == 0 ? null : item.itemHash,
    name: (fromCatalog != null && fromCatalog.isNotEmpty) ? fromCatalog : null,
  );
}
