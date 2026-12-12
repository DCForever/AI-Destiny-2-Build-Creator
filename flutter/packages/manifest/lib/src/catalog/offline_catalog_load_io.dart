import 'dart:isolate';

import 'package:destiny2_storage/destiny2_storage.dart';

import '../entity_cache.dart';
import '../types/records.dart';
import '../types/services.dart';
import '../types/stores.dart';
import 'catalog_item.dart';
import 'catalog_projector.dart';

typedef OfflineCatalogNativeLoad = ({
  List<CatalogItem> items,
  Map<int, List<WeaponPerkColumn>> perkColumnsByHash,
  Map<String, int> storeCounts,
});

const bool supportsNativeOfflineCatalogLoad = true;

Future<OfflineCatalogNativeLoad> loadOfflineCatalogNative({
  required String basePath,
  required String version,
}) =>
    Isolate.run(() => _load(basePath: basePath, version: version));

Future<OfflineCatalogNativeLoad> _load({
  required String basePath,
  required String version,
}) async {
  final cache = FileEntityCache(
    storageRoot: StorageRoot(basePath: basePath),
    version: version,
  );
  final weapons = await _tryStore<WeaponRecord>(cache, MvpStoreName.weapons);
  final exoticWeapons = await _tryStore<ExoticWeaponRecord>(
    cache,
    MvpStoreName.exoticWeapons,
  );
  final exoticArmor = await _tryStore<ExoticArmorRecord>(
    cache,
    MvpStoreName.exoticArmor,
  );
  final legendaryArmor = await _tryStore<LegendaryArmorRecord>(
    cache,
    MvpStoreName.legendaryArmor,
  );
  final aspects = await _tryStore<AspectRecord>(cache, MvpStoreName.aspects);
  final fragments = await _tryStore<FragmentRecord>(
    cache,
    MvpStoreName.fragments,
  );
  final abilities = await _tryStore<AbilityRecord>(
    cache,
    MvpStoreName.abilities,
  );
  final mods = await _tryStore<ModRecord>(cache, MvpStoreName.mods);
  final perkColumnsByHash = <int, List<WeaponPerkColumn>>{
    for (final weapon in weapons)
      if (weapon.perkColumns.isNotEmpty)
        weapon.hash: List<WeaponPerkColumn>.unmodifiable(weapon.perkColumns),
    for (final weapon in exoticWeapons)
      if (weapon.perkColumns.isNotEmpty)
        weapon.hash: List<WeaponPerkColumn>.unmodifiable(weapon.perkColumns),
  };
  return (
    items: projectMvpStores(
      weapons: weapons,
      exoticWeapons: exoticWeapons,
      exoticArmor: exoticArmor,
      legendaryArmor: legendaryArmor,
      aspects: aspects,
      fragments: fragments,
      abilities: abilities,
      mods: mods,
    ),
    perkColumnsByHash: Map<int, List<WeaponPerkColumn>>.unmodifiable(
      perkColumnsByHash,
    ),
    storeCounts: <String, int>{
      MvpStoreName.weapons.fileStem: weapons.length,
      MvpStoreName.exoticWeapons.fileStem: exoticWeapons.length,
      MvpStoreName.exoticArmor.fileStem: exoticArmor.length,
      MvpStoreName.legendaryArmor.fileStem: legendaryArmor.length,
      MvpStoreName.aspects.fileStem: aspects.length,
      MvpStoreName.fragments.fileStem: fragments.length,
      MvpStoreName.abilities.fileStem: abilities.length,
      MvpStoreName.mods.fileStem: mods.length,
    },
  );
}

Future<List<T>> _tryStore<T>(FileEntityCache cache, MvpStoreName store) async {
  try {
    return await cache.getStore<T>(store);
  } on EntityCacheException {
    return const [];
  }
}
