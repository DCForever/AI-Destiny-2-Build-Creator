import 'package:destiny2_bungie/destiny2_bungie.dart';
import 'package:destiny2_domain/destiny2_domain.dart';
import 'package:destiny2_storage/destiny2_storage.dart';
import 'package:destiny2_windows_host/builds_mock/builds_mock_models.dart';
import 'package:destiny2_windows_host/new_ui/apply/auto_backup_build.dart';
import 'package:destiny2_windows_host/new_ui/apply/character_backup_build_store.dart';
import 'package:destiny2_windows_host/new_ui/apply/saved_build_fingerprint.dart';
import 'package:destiny2_windows_host/new_ui/apply/subclass_element.dart';
import 'package:destiny2_windows_host/new_ui/apply/worn_item_identity.dart';
import 'package:destiny2_windows_host/new_ui/apply/worn_loadout.dart';
import 'package:destiny2_windows_host/new_ui/apply/worn_loadout_reader.dart';
import 'package:flutter_test/flutter_test.dart';

MockBuild _matrixShaped({
  required String id,
  required String subclass,
  String exoticArmor = 'Boots of the Assembler',
  String exoticWeapon = 'Lumina',
  List<String> fragmentNames = const ['Ember of Ashes'],
}) {
  return MockBuild(
    id: id,
    name: '$exoticArmor + $exoticWeapon',
    subclass: subclass,
    exoticArmor: exoticArmor,
    exoticWeapon: exoticWeapon,
    exoticWeaponSlot: 'primary',
    // Live matrix mapping: no slotted armor on the build itself.
    slots: const [],
    loop: 'loop',
    artifact: const MockArtifact(name: '—', season: ''),
    setBonuses: const [],
    stats: const [],
    fragmentNames: fragmentNames,
    usesWeaponNames: const ['Sunshot', 'Thunderlord'],
  );
}

FillInSavedBuildPlan _fillInFor(String buildId) {
  return FillInSavedBuildPlan(
    buildId: buildId,
    missing: const [],
    applied: const [
      FillInAppliedSlot(
        slotWire: 'helmet',
        label: 'Boots of the Assembler',
        originalLabel: 'Boots of the Assembler',
        itemHash: 101,
      ),
      FillInAppliedSlot(
        slotWire: 'arms',
        label: 'Aion Gauntlets',
        originalLabel: 'Aion Gauntlets',
        itemHash: 102,
      ),
      FillInAppliedSlot(
        slotWire: 'chest',
        label: 'Aion Chest',
        originalLabel: 'Aion Chest',
        itemHash: 103,
      ),
      FillInAppliedSlot(
        slotWire: 'legs',
        label: 'Aion Legs',
        originalLabel: 'Aion Legs',
        itemHash: 104,
      ),
      FillInAppliedSlot(
        slotWire: 'class_item',
        label: 'Aion Bond',
        originalLabel: 'Aion Bond',
        itemHash: 105,
      ),
      FillInAppliedSlot(
        slotWire: 'primary',
        label: 'Lumina',
        originalLabel: 'Lumina',
        itemHash: 201,
      ),
    ],
  );
}

CachedDimLoadout _dimLoadout({
  required int subclassHash,
  required String subclassName,
  List<CachedDimItem> items = const [],
  List<CachedDimNamedHash> plugs = const [],
}) {
  return CachedDimLoadout(
    shareId: 'share-1',
    name: 'DIM Solar',
    classType: 2,
    items: items,
    subclassPlugs: plugs,
    mods: const [],
    artifactPerks: const [],
    subclass: CachedDimSubclass(hash: subclassHash, name: subclassName),
  );
}

void _expectFingerprintPresent(WornLoadout? fingerprint) {
  expect(fingerprint, isNot(equals(null)));
}

void _expectKineticEmpty(WornLoadout fingerprint) {
  expect(fingerprint.weaponSlot('kinetic').isEmpty, isTrue);
}

void _expectNotSameWorn(WornLoadout worn, WornLoadout fingerprint) {
  expect(worn.matchesSameBuild(fingerprint), isFalse);
}

WornLoadout _wornMatchingFillIn({
  String helmet = 'Boots of the Assembler',
  int helmetHash = 101,
  List<String> fragments = const ['Ember of Ashes'],
  WornItemIdentity? subclass,
}) {
  return WornLoadout(
    armor: {
      'helmet': WornItemIdentity(itemHash: helmetHash, name: helmet),
      'arms': const WornItemIdentity(itemHash: 102, name: 'Aion Gauntlets'),
      'chest': const WornItemIdentity(itemHash: 103, name: 'Aion Chest'),
      'legs': const WornItemIdentity(itemHash: 104, name: 'Aion Legs'),
      'class_item': const WornItemIdentity(itemHash: 105, name: 'Aion Bond'),
    },
    weapons: {
      'kinetic': const WornItemIdentity(itemHash: 201, name: 'Lumina'),
    },
    subclass: subclass ?? WornItemIdentity.fromName('Solar'),
    fragments: [for (final f in fragments) WornItemIdentity.fromName(f)],
  );
}

void main() {
  test(
      'matrix slots empty + Fill In plan matches worn; different armor does not',
      () {
    final saved = _matrixShaped(id: 'm1', subclass: 'Solar');
    final plan = _fillInFor('m1');
    final fingerprint = wornLoadoutFromSavedBuild(
      build: saved,
      fillInPlan: plan,
    );
    _expectFingerprintPresent(fingerprint);

    final worn = _wornMatchingFillIn();
    expect(worn.matchesSameBuild(fingerprint!), isTrue);
    expect(
      findMatchingSavedBuild(
        worn: worn,
        savedBuilds: [saved],
        fillInPlans: {'m1': plan},
      )?.id,
      'm1',
    );

    final differentArmor = _wornMatchingFillIn(
      helmet: 'Dawn Chorus',
      helmetHash: 999,
    );
    expect(differentArmor.matchesSameBuild(fingerprint), isFalse);
    expect(
      findMatchingSavedBuild(
        worn: differentArmor,
        savedBuilds: [saved],
        fillInPlans: {'m1': plan},
      ),
      isNull,
    );
  });

  test(
      'matrix slots empty + DIM items match; usesWeaponNames list order ignored',
      () {
    final saved = _matrixShaped(id: 'm2', subclass: 'Solar');
    final dim = _dimLoadout(
      subclassHash: 9001,
      subclassName: 'Solar',
      items: const [
        CachedDimItem(
          hash: 101,
          name: 'Boots of the Assembler',
          itemType: 'Helmet',
          tier: 'Exotic',
        ),
        CachedDimItem(
          hash: 102,
          name: 'Aion Gauntlets',
          itemType: 'Gauntlets',
          tier: 'Legendary',
        ),
        CachedDimItem(
          hash: 103,
          name: 'Aion Chest',
          itemType: 'Chest Armor',
          tier: 'Legendary',
        ),
        CachedDimItem(
          hash: 104,
          name: 'Aion Legs',
          itemType: 'Leg Armor',
          tier: 'Legendary',
        ),
        CachedDimItem(
          hash: 105,
          name: 'Aion Bond',
          itemType: 'Class Item',
          tier: 'Legendary',
        ),
        CachedDimItem(
          hash: 201,
          name: 'Lumina',
          itemType: 'Kinetic Weapon',
          tier: 'Exotic',
        ),
      ],
    );
    final fingerprint = wornLoadoutFromSavedBuild(
      build: saved,
      dimLoadout: dim,
    )!;
    // usesWeaponNames must not invent energy/power slots.
    expect(fingerprint.weaponSlot('energy').isEmpty, isTrue);
    expect(fingerprint.weaponSlot('power').isEmpty, isTrue);

    final worn = _wornMatchingFillIn();
    expect(worn.matchesSameBuild(fingerprint), isTrue);
  });

  test(
      'live inventory rows + catalog fragment hashes classify fragments; '
      'fragment difference is not the same build',
      () {
    const characterId = 'char-1';
    const fragmentHash = 555001;
    const aspectHash = 555002;
    const abilityHash = 555003;
    final items = [
      RawInventoryItem(
        instanceId: 'a1',
        itemHash: 101,
        bucketHash: 3448274439,
        location: 'equipped',
        characterId: characterId,
      ),
      RawInventoryItem(
        instanceId: 'sub',
        itemHash: 9001,
        bucketHash: kSubclassBucketHash,
        location: 'equipped',
        characterId: characterId,
        socketCapture: const [
          RawSocketCapture(socketIndex: 0, equippedPlugHash: abilityHash),
          RawSocketCapture(socketIndex: 1, equippedPlugHash: aspectHash),
          RawSocketCapture(socketIndex: 2, equippedPlugHash: fragmentHash),
        ],
      ),
    ];
    final worn = wornLoadoutFromEquippedItems(
      items: items,
      characterId: characterId,
      // No injected plug-name map — classify by catalog fragment hashes only.
      plugNameByHash: const {
        fragmentHash: 'Ember of Ashes',
        aspectHash: 'Icarus Dash',
      },
      fragmentPlugHashes: const {fragmentHash},
      aspectPlugHashes: const {aspectHash},
    );
    expect(worn.fragments, hasLength(1));
    expect(worn.fragments.single.itemHash, fragmentHash);
    expect(worn.fragments.single.name, 'Ember of Ashes');
    expect(worn.aspects, hasLength(1));
    expect(worn.aspects.single.itemHash, aspectHash);
    // Ability plug is neither fragment nor aspect.
    expect(
      worn.fragments.any((f) => f.itemHash == abilityHash),
      isFalse,
    );

    final saved = WornLoadout(
      armor: {
        'helmet': const WornItemIdentity(itemHash: 101, name: 'Boots'),
      },
      subclass: const WornItemIdentity(itemHash: 9001),
      fragments: const [WornItemIdentity(name: 'Ember of Benevolence')],
    );
    expect(worn.matchesSameBuild(saved), isFalse);
  });

  test(
      'live subclass hash maps through DIM subclass hash/name to saved element; '
      'different element does not match',
      () {
    const subclassHash = 4246541275;
    final saved = _matrixShaped(id: 'm3', subclass: 'Solar');
    final plan = _fillInFor('m3');
    final dim = _dimLoadout(subclassHash: subclassHash, subclassName: 'Solar');
    final hashMap = subclassHashToElementFromDimLoadouts([dim]);
    expect(hashMap[subclassHash], 'Solar');

    final worn = _wornMatchingFillIn(
      subclass: const WornItemIdentity(itemHash: subclassHash),
    );
    expect(
      findMatchingSavedBuild(
        worn: worn,
        savedBuilds: [saved],
        fillInPlans: {'m3': plan},
        dimLoadoutFor: (_) => dim,
        subclassHashToElement: hashMap,
      )?.id,
      'm3',
    );

    final voidWorn = _wornMatchingFillIn(
      subclass: const WornItemIdentity(itemHash: subclassHash + 1),
    );
    expect(
      findMatchingSavedBuild(
        worn: voidWorn,
        savedBuilds: [saved],
        fillInPlans: {'m3': plan},
        dimLoadoutFor: (_) => dim,
        subclassHashToElement: hashMap,
      ),
      isNull,
    );
  });

  test(
      'Warlock subclass item name maps to element without DIM',
      () {
    expect(
      resolveSubclassElementLabel(
        WornItemIdentity.fromName('Dawnblade'),
      ),
      'Solar',
    );
    expect(
      resolveSubclassElementLabel(
        const WornItemIdentity(itemHash: 1),
      ),
      isNull,
    );
  });

  test(
      'auto-backup stored WornLoadout matches later hash-only worn subclass',
      () {
    const subclassHash = 777001;
    final worn = WornLoadout(
      armor: {
        'helmet': const WornItemIdentity(itemHash: 11, name: 'Dawn Chorus'),
        'arms': const WornItemIdentity(itemHash: 12, name: 'Arms'),
        'chest': const WornItemIdentity(itemHash: 13, name: 'Chest'),
        'legs': const WornItemIdentity(itemHash: 14, name: 'Legs'),
        'class_item': const WornItemIdentity(itemHash: 15, name: 'Bond'),
      },
      weapons: {
        'kinetic': const WornItemIdentity(itemHash: 21, name: 'Ergo Sum'),
      },
      subclass: const WornItemIdentity(itemHash: subclassHash),
      fragments: const [
        WornItemIdentity(itemHash: 31, name: 'Facet of Courage'),
      ],
    );
    final record = CharacterBackupBuildRecord(
      id: 'bak-1',
      name: '2026-12-07 1:57 PM Warlock Equipped',
      createdAt: '2026-12-07T21:57:00Z',
      worn: worn,
    );
    final projected = mockBuildFromCharacterBackup(record);
    // Projection may show Item <hash> for unresolved subclass name.
    expect(projected.subclass.contains('$subclassHash'), isTrue);

    expect(
      findMatchingSavedBuild(
        worn: worn,
        savedBuilds: [projected],
        autoBackupWornByBuildId: {
          projected.id: record.worn,
        },
      )?.id,
      projected.id,
    );

    // Name-only projection without stored worn must not false-match hash-only.
    expect(
      findMatchingSavedBuild(
        worn: worn,
        savedBuilds: [projected],
      ),
      isNull,
    );
  });

  test(
      'fragment hash matches named fragment via WornItemIdentity.matches',
      () {
    final hashOnly = const WornItemIdentity(itemHash: 42);
    final named = const WornItemIdentity(itemHash: 42, name: 'Ember of Ashes');
    expect(hashOnly.matches(named), isTrue);
    expect(
      identitySetsMatch([hashOnly], [named]),
      isTrue,
    );
  });

  test(
      'saved build with no armor in slots/plan/DIM is not a proven match',
      () {
    final saved = _matrixShaped(id: 'empty', subclass: 'Solar');
    expect(wornLoadoutFromSavedBuild(build: saved), isNull);
    expect(
      findMatchingSavedBuild(
        worn: _wornMatchingFillIn(),
        savedBuilds: [saved],
      ),
      isNull,
    );
  });

  test(
      'compiled DIM Warlock Bond + category weapons match via catalog slots',
      () {
    final saved = _matrixShaped(
      id: 'dim-live',
      subclass: 'Solar',
      fragmentNames: const ['Ember of Ashes'],
    );
    // Real compiled-cache itemType strings (not Class Item / Kinetic Weapon).
    final dim = _dimLoadout(
      subclassHash: 4246541275,
      subclassName: 'Dawnblade',
      items: const [
        CachedDimItem(
          hash: 101,
          name: 'Boots of the Assembler',
          itemType: 'Helmet',
          tier: 'Exotic',
        ),
        CachedDimItem(
          hash: 102,
          name: 'Aion Gauntlets',
          itemType: 'Gauntlets',
          tier: 'Legendary',
        ),
        CachedDimItem(
          hash: 103,
          name: 'Aion Chest',
          itemType: 'Chest Armor',
          tier: 'Legendary',
        ),
        CachedDimItem(
          hash: 104,
          name: 'Aion Legs',
          itemType: 'Leg Armor',
          tier: 'Legendary',
        ),
        CachedDimItem(
          hash: 105,
          name: 'Seventh Seraph Bond',
          itemType: 'Warlock Bond',
          tier: 'Legendary',
        ),
        CachedDimItem(
          hash: 201,
          name: 'Lumina',
          itemType: 'Hand Cannon',
          tier: 'Exotic',
        ),
        CachedDimItem(
          hash: 202,
          name: 'No Time to Explain',
          itemType: 'Pulse Rifle',
          tier: 'Exotic',
        ),
        CachedDimItem(
          hash: 203,
          name: 'Two-Tailed Fox',
          itemType: 'Rocket Launcher',
          tier: 'Exotic',
        ),
      ],
      plugs: const [
        CachedDimNamedHash(hash: 1, name: 'Ability A'),
        CachedDimNamedHash(hash: 2, name: 'Ability B'),
        CachedDimNamedHash(hash: 3, name: 'Ability C'),
        CachedDimNamedHash(hash: 4, name: 'Ability D'),
        CachedDimNamedHash(hash: 5, name: 'Ability E'),
        CachedDimNamedHash(hash: 6, name: 'Aspect One'),
        CachedDimNamedHash(hash: 7, name: 'Aspect Two'),
        CachedDimNamedHash(hash: 8, name: 'Ember of Ashes'),
      ],
    );
    const catalogSlots = <int, String>{
      201: 'Kinetic',
      202: 'Energy',
      203: 'Power',
    };

    expect(dimItemTypeToWornWire(dim.items[4]), 'class_item');
    expect(
      dimItemTypeToWornWire(dim.items[5], catalogSlotByHash: catalogSlots),
      'kinetic',
    );
    expect(
      dimItemTypeToWornWire(dim.items[6], catalogSlotByHash: catalogSlots),
      'energy',
    );
    expect(
      dimItemTypeToWornWire(dim.items[7], catalogSlotByHash: catalogSlots),
      'power',
    );
    // Without catalog slots, category names do not invent a weapon wire.
    expect(dimItemTypeToWornWire(dim.items[5]), isNull);

    final fingerprint = wornLoadoutFromSavedBuild(
      build: saved,
      dimLoadout: dim,
      catalogSlotByHash: catalogSlots,
    );
    _expectFingerprintPresent(fingerprint);
    expect(fingerprint!.armorSlot('class_item').name, 'Seventh Seraph Bond');
    expect(fingerprint.weaponSlot('kinetic').name, 'Lumina');
    expect(fingerprint.weaponSlot('energy').name, 'No Time to Explain');
    expect(fingerprint.weaponSlot('power').name, 'Two-Tailed Fox');

    final worn = WornLoadout(
      armor: {
        'helmet': const WornItemIdentity(itemHash: 101, name: 'Boots of the Assembler'),
        'arms': const WornItemIdentity(itemHash: 102, name: 'Aion Gauntlets'),
        'chest': const WornItemIdentity(itemHash: 103, name: 'Aion Chest'),
        'legs': const WornItemIdentity(itemHash: 104, name: 'Aion Legs'),
        'class_item':
            const WornItemIdentity(itemHash: 105, name: 'Seventh Seraph Bond'),
      },
      weapons: {
        'kinetic': const WornItemIdentity(itemHash: 201, name: 'Lumina'),
        'energy':
            const WornItemIdentity(itemHash: 202, name: 'No Time to Explain'),
        'power': const WornItemIdentity(itemHash: 203, name: 'Two-Tailed Fox'),
      },
      subclass: const WornItemIdentity(itemHash: 4246541275),
      fragments: const [WornItemIdentity(name: 'Ember of Ashes')],
    );
    expect(
      findMatchingSavedBuild(
        worn: worn,
        savedBuilds: [saved],
        dimLoadoutFor: (_) => dim,
        subclassHashToElement: subclassHashToElementFromDimLoadouts([dim]),
        catalogSlotByHash: catalogSlots,
      )?.id,
      'dim-live',
    );

    // Negative: different class item.
    final otherBond = WornLoadout(
      armor: {
        ...worn.armor,
        'class_item':
            const WornItemIdentity(itemHash: 999, name: 'Other Bond'),
      },
      weapons: worn.weapons,
      subclass: worn.subclass,
      fragments: worn.fragments,
    );
    expect(
      findMatchingSavedBuild(
        worn: otherBond,
        savedBuilds: [saved],
        dimLoadoutFor: (_) => dim,
        subclassHashToElement: subclassHashToElementFromDimLoadouts([dim]),
        catalogSlotByHash: catalogSlots,
      ),
      isNull,
    );

    // Negative: different weapon.
    final otherWeapon = WornLoadout(
      armor: worn.armor,
      weapons: {
        ...worn.weapons,
        'kinetic': const WornItemIdentity(itemHash: 888, name: 'Sunshot'),
      },
      subclass: worn.subclass,
      fragments: worn.fragments,
    );
    expect(
      findMatchingSavedBuild(
        worn: otherWeapon,
        savedBuilds: [saved],
        dimLoadoutFor: (_) => dim,
        subclassHashToElement: subclassHashToElementFromDimLoadouts([dim]),
        catalogSlotByHash: catalogSlots,
      ),
      isNull,
    );
  });

  test(
      'DIM category weapon without catalog slot stays unplaced and does not match',
      () {
    // No exoticWeaponSlot fill — only DIM can supply weapons for this case.
    final saved = MockBuild(
      id: 'dim-noslot',
      name: 'Boots of the Assembler + Lumina',
      subclass: 'Solar',
      exoticArmor: 'Boots of the Assembler',
      exoticWeapon: 'Lumina',
      exoticWeaponSlot: null,
      slots: const [],
      loop: 'loop',
      artifact: const MockArtifact(name: '—', season: ''),
      setBonuses: const [],
      stats: const [],
      fragmentNames: const ['Ember of Ashes'],
      usesWeaponNames: const ['Sunshot', 'Thunderlord'],
    );
    final dim = _dimLoadout(
      subclassHash: 1,
      subclassName: 'Dawnblade',
      items: const [
        CachedDimItem(
          hash: 101,
          name: 'Boots of the Assembler',
          itemType: 'Helmet',
          tier: 'Exotic',
        ),
        CachedDimItem(
          hash: 102,
          name: 'Aion Gauntlets',
          itemType: 'Gauntlets',
          tier: 'Legendary',
        ),
        CachedDimItem(
          hash: 103,
          name: 'Aion Chest',
          itemType: 'Chest Armor',
          tier: 'Legendary',
        ),
        CachedDimItem(
          hash: 104,
          name: 'Aion Legs',
          itemType: 'Leg Armor',
          tier: 'Legendary',
        ),
        CachedDimItem(
          hash: 105,
          name: 'Seventh Seraph Bond',
          itemType: 'Warlock Bond',
          tier: 'Legendary',
        ),
        CachedDimItem(
          hash: 201,
          name: 'Lumina',
          itemType: 'Hand Cannon',
          tier: 'Exotic',
        ),
      ],
    );
    // No catalog slot for 201 — Hand Cannon must not invent kinetic.
    final fingerprint = wornLoadoutFromSavedBuild(
      build: saved,
      dimLoadout: dim,
      catalogSlotByHash: const {},
    )!;
    _expectKineticEmpty(fingerprint);
    expect(fingerprint.armorSlot('class_item').name, 'Seventh Seraph Bond');

    final worn = WornLoadout(
      armor: {
        'helmet': const WornItemIdentity(itemHash: 101, name: 'Boots of the Assembler'),
        'arms': const WornItemIdentity(itemHash: 102, name: 'Aion Gauntlets'),
        'chest': const WornItemIdentity(itemHash: 103, name: 'Aion Chest'),
        'legs': const WornItemIdentity(itemHash: 104, name: 'Aion Legs'),
        'class_item':
            const WornItemIdentity(itemHash: 105, name: 'Seventh Seraph Bond'),
      },
      weapons: {
        'kinetic': const WornItemIdentity(itemHash: 201, name: 'Lumina'),
      },
      subclass: WornItemIdentity.fromName('Solar'),
      fragments: const [WornItemIdentity(name: 'Ember of Ashes')],
    );
    _expectNotSameWorn(worn, fingerprint);
    expect(
      findMatchingSavedBuild(
        worn: worn,
        savedBuilds: [saved],
        dimLoadoutFor: (_) => dim,
        catalogSlotByHash: const {},
      ),
      isNull,
    );
  });

  test(
      'DIM category weapon missing from catalog places via manifest bucket',
      () {
    const missingCatalogWeaponHash = 880001;
    final saved = MockBuild(
      id: 'dim-bucket',
      name: 'Boots + Missing Catalog HC',
      subclass: 'Solar',
      exoticArmor: 'Boots of the Assembler',
      exoticWeapon: '',
      exoticWeaponSlot: null,
      slots: const [],
      loop: 'loop',
      artifact: const MockArtifact(name: '—', season: ''),
      setBonuses: const [],
      stats: const [],
      fragmentNames: const ['Ember of Ashes'],
    );
    final dim = _dimLoadout(
      subclassHash: 1,
      subclassName: 'Dawnblade',
      items: const [
        CachedDimItem(
          hash: 101,
          name: 'Boots of the Assembler',
          itemType: 'Helmet',
          tier: 'Exotic',
        ),
        CachedDimItem(
          hash: 102,
          name: 'Aion Gauntlets',
          itemType: 'Gauntlets',
          tier: 'Legendary',
        ),
        CachedDimItem(
          hash: 103,
          name: 'Aion Chest',
          itemType: 'Chest Armor',
          tier: 'Legendary',
        ),
        CachedDimItem(
          hash: 104,
          name: 'Aion Legs',
          itemType: 'Leg Armor',
          tier: 'Legendary',
        ),
        CachedDimItem(
          hash: 105,
          name: 'Seventh Seraph Bond',
          itemType: 'Warlock Bond',
          tier: 'Legendary',
        ),
        CachedDimItem(
          hash: missingCatalogWeaponHash,
          name: 'Uncatalogued Hand Cannon',
          itemType: 'Hand Cannon',
          tier: 'Legendary',
        ),
      ],
    );
    // Kinetic bucket — not in catalogSlotByHash.
    const buckets = <int, int>{
      missingCatalogWeaponHash: 1498876634,
    };
    expect(
      dimItemTypeToWornWire(
        dim.items.last,
        catalogSlotByHash: const {},
        manifestBucketByHash: buckets,
      ),
      'kinetic',
    );
    // Manifest bucket wins over a conflicting catalog slot.
    expect(
      dimItemTypeToWornWire(
        dim.items.last,
        catalogSlotByHash: const {missingCatalogWeaponHash: 'Power'},
        manifestBucketByHash: buckets,
      ),
      'kinetic',
    );

    final fingerprint = wornLoadoutFromSavedBuild(
      build: saved,
      dimLoadout: dim,
      catalogSlotByHash: const {},
      manifestBucketByHash: buckets,
    )!;
    expect(
      fingerprint.weaponSlot('kinetic').itemHash,
      missingCatalogWeaponHash,
    );

    final worn = WornLoadout(
      armor: {
        'helmet':
            const WornItemIdentity(itemHash: 101, name: 'Boots of the Assembler'),
        'arms': const WornItemIdentity(itemHash: 102, name: 'Aion Gauntlets'),
        'chest': const WornItemIdentity(itemHash: 103, name: 'Aion Chest'),
        'legs': const WornItemIdentity(itemHash: 104, name: 'Aion Legs'),
        'class_item':
            const WornItemIdentity(itemHash: 105, name: 'Seventh Seraph Bond'),
      },
      weapons: {
        'kinetic': const WornItemIdentity(
          itemHash: missingCatalogWeaponHash,
          name: 'Uncatalogued Hand Cannon',
        ),
      },
      subclass: WornItemIdentity.fromName('Solar'),
      fragments: const [WornItemIdentity(name: 'Ember of Ashes')],
    );
    expect(
      findMatchingSavedBuild(
        worn: worn,
        savedBuilds: [saved],
        dimLoadoutFor: (_) => dim,
        catalogSlotByHash: const {},
        manifestBucketByHash: buckets,
      )?.id,
      'dim-bucket',
    );

    // Negative: different weapon.
    final other = WornLoadout(
      armor: worn.armor,
      weapons: {
        'kinetic': const WornItemIdentity(itemHash: 999, name: 'Sunshot'),
      },
      subclass: worn.subclass,
      fragments: worn.fragments,
    );
    expect(
      findMatchingSavedBuild(
        worn: other,
        savedBuilds: [saved],
        dimLoadoutFor: (_) => dim,
        catalogSlotByHash: const {},
        manifestBucketByHash: buckets,
      ),
      isNull,
    );
  });

  test(
      'DIM weapon with neither catalog slot nor manifest bucket stays unplaced',
      () {
    final saved = MockBuild(
      id: 'dim-neither',
      name: 'Neither',
      subclass: 'Solar',
      exoticArmor: 'Boots of the Assembler',
      exoticWeapon: '',
      exoticWeaponSlot: null,
      slots: const [],
      loop: 'loop',
      artifact: const MockArtifact(name: '—', season: ''),
      setBonuses: const [],
      stats: const [],
      fragmentNames: const ['Ember of Ashes'],
    );
    final dim = _dimLoadout(
      subclassHash: 1,
      subclassName: 'Dawnblade',
      items: const [
        CachedDimItem(
          hash: 101,
          name: 'Boots of the Assembler',
          itemType: 'Helmet',
          tier: 'Exotic',
        ),
        CachedDimItem(
          hash: 102,
          name: 'Aion Gauntlets',
          itemType: 'Gauntlets',
          tier: 'Legendary',
        ),
        CachedDimItem(
          hash: 103,
          name: 'Aion Chest',
          itemType: 'Chest Armor',
          tier: 'Legendary',
        ),
        CachedDimItem(
          hash: 104,
          name: 'Aion Legs',
          itemType: 'Leg Armor',
          tier: 'Legendary',
        ),
        CachedDimItem(
          hash: 105,
          name: 'Seventh Seraph Bond',
          itemType: 'Warlock Bond',
          tier: 'Legendary',
        ),
        CachedDimItem(
          hash: 201,
          name: 'Orphan Weapon',
          itemType: 'Hand Cannon',
          tier: 'Legendary',
        ),
      ],
    );
    final fingerprint = wornLoadoutFromSavedBuild(
      build: saved,
      dimLoadout: dim,
      catalogSlotByHash: const {},
      manifestBucketByHash: const {},
    )!;
    _expectKineticEmpty(fingerprint);

    final worn = WornLoadout(
      armor: {
        'helmet':
            const WornItemIdentity(itemHash: 101, name: 'Boots of the Assembler'),
        'arms': const WornItemIdentity(itemHash: 102, name: 'Aion Gauntlets'),
        'chest': const WornItemIdentity(itemHash: 103, name: 'Aion Chest'),
        'legs': const WornItemIdentity(itemHash: 104, name: 'Aion Legs'),
        'class_item':
            const WornItemIdentity(itemHash: 105, name: 'Seventh Seraph Bond'),
      },
      weapons: {
        'kinetic':
            const WornItemIdentity(itemHash: 201, name: 'Orphan Weapon'),
      },
      subclass: WornItemIdentity.fromName('Solar'),
      fragments: const [WornItemIdentity(name: 'Ember of Ashes')],
    );
    _expectNotSameWorn(worn, fingerprint);
  });

  test(
      'Festival Mask with no Helmet item fills helmet via manifest bucket',
      () {
    final saved = MockBuild(
      id: 'dim-mask',
      name: 'Festival Mask build',
      subclass: 'Solar',
      exoticArmor: '',
      exoticWeapon: '',
      exoticWeaponSlot: null,
      slots: const [],
      loop: 'loop',
      artifact: const MockArtifact(name: '—', season: ''),
      setBonuses: const [],
      stats: const [],
      fragmentNames: const ['Ember of Ashes'],
    );
    const maskHash = 660001;
    final dim = _dimLoadout(
      subclassHash: 1,
      subclassName: 'Dawnblade',
      items: const [
        // No Helmet item — Festival Mask only.
        CachedDimItem(
          hash: maskHash,
          name: 'Festival Mask of Sol',
          itemType: 'Festival Mask',
          tier: 'Legendary',
        ),
        CachedDimItem(
          hash: 102,
          name: 'Aion Gauntlets',
          itemType: 'Gauntlets',
          tier: 'Legendary',
        ),
        CachedDimItem(
          hash: 103,
          name: 'Aion Chest',
          itemType: 'Chest Armor',
          tier: 'Legendary',
        ),
        CachedDimItem(
          hash: 104,
          name: 'Aion Legs',
          itemType: 'Leg Armor',
          tier: 'Legendary',
        ),
        CachedDimItem(
          hash: 105,
          name: 'Seventh Seraph Bond',
          itemType: 'Warlock Bond',
          tier: 'Legendary',
        ),
      ],
    );
    const buckets = <int, int>{maskHash: 3448274439};
    // Bucket path (also covered by itemType Festival Mask).
    expect(
      wornSlotFromEquipmentBucket(3448274439),
      'helmet',
    );
    final fingerprint = wornLoadoutFromSavedBuild(
      build: saved,
      dimLoadout: dim,
      manifestBucketByHash: buckets,
    )!;
    expect(fingerprint.armorSlot('helmet').itemHash, maskHash);

    final worn = WornLoadout(
      armor: {
        'helmet': const WornItemIdentity(
          itemHash: maskHash,
          name: 'Festival Mask of Sol',
        ),
        'arms': const WornItemIdentity(itemHash: 102, name: 'Aion Gauntlets'),
        'chest': const WornItemIdentity(itemHash: 103, name: 'Aion Chest'),
        'legs': const WornItemIdentity(itemHash: 104, name: 'Aion Legs'),
        'class_item':
            const WornItemIdentity(itemHash: 105, name: 'Seventh Seraph Bond'),
      },
      subclass: WornItemIdentity.fromName('Solar'),
      fragments: const [WornItemIdentity(name: 'Ember of Ashes')],
    );
    expect(
      findMatchingSavedBuild(
        worn: worn,
        savedBuilds: [saved],
        dimLoadoutFor: (_) => dim,
        manifestBucketByHash: buckets,
      )?.id,
      'dim-mask',
    );

    // Negative: different Festival Mask.
    final other = WornLoadout(
      armor: {
        ...worn.armor,
        'helmet': const WornItemIdentity(
          itemHash: 660002,
          name: 'Other Festival Mask',
        ),
      },
      subclass: worn.subclass,
      fragments: worn.fragments,
    );
    expect(
      findMatchingSavedBuild(
        worn: other,
        savedBuilds: [saved],
        dimLoadoutFor: (_) => dim,
        manifestBucketByHash: buckets,
      ),
      isNull,
    );
  });

  test(
      'saved subclass not stated falls through to DIM Prismatic Warlock',
      () {
    final saved = MockBuild(
      id: 'not-stated-prismatic',
      name: 'Not stated matrix',
      subclass: 'not stated',
      exoticArmor: 'Boots of the Assembler',
      exoticWeapon: '',
      exoticWeaponSlot: null,
      slots: const [],
      loop: 'loop',
      artifact: const MockArtifact(name: '—', season: ''),
      setBonuses: const [],
      stats: const [],
      fragmentNames: const ['Facet of Courage', 'Facet of Dawn'],
    );
    final dim = _dimLoadout(
      subclassHash: 9301,
      subclassName: 'Prismatic Warlock',
      items: const [
        CachedDimItem(
          hash: 101,
          name: 'Boots of the Assembler',
          itemType: 'Helmet',
          tier: 'Exotic',
        ),
        CachedDimItem(
          hash: 102,
          name: 'Aion Gauntlets',
          itemType: 'Gauntlets',
          tier: 'Legendary',
        ),
        CachedDimItem(
          hash: 103,
          name: 'Aion Chest',
          itemType: 'Chest Armor',
          tier: 'Legendary',
        ),
        CachedDimItem(
          hash: 104,
          name: 'Aion Legs',
          itemType: 'Leg Armor',
          tier: 'Legendary',
        ),
        CachedDimItem(
          hash: 105,
          name: 'Aion Bond',
          itemType: 'Warlock Bond',
          tier: 'Legendary',
        ),
      ],
    );
    final fingerprint = wornLoadoutFromSavedBuild(
      build: saved,
      dimLoadout: dim,
    )!;
    expect(fingerprint.subclass.name, 'Prismatic');

    final worn = WornLoadout(
      armor: {
        'helmet':
            const WornItemIdentity(itemHash: 101, name: 'Boots of the Assembler'),
        'arms':
            const WornItemIdentity(itemHash: 102, name: 'Aion Gauntlets'),
        'chest': const WornItemIdentity(itemHash: 103, name: 'Aion Chest'),
        'legs': const WornItemIdentity(itemHash: 104, name: 'Aion Legs'),
        'class_item': const WornItemIdentity(itemHash: 105, name: 'Aion Bond'),
      },
      subclass: WornItemIdentity.fromName('Prismatic'),
      fragments: const [
        WornItemIdentity(name: 'Facet of Courage'),
        WornItemIdentity(name: 'Facet of Dawn'),
      ],
    );
    expect(
      findMatchingSavedBuild(
        worn: worn,
        savedBuilds: [saved],
        dimLoadoutFor: (_) => dim,
      )?.id,
      'not-stated-prismatic',
    );

    final other = WornLoadout(
      armor: worn.armor,
      subclass: worn.subclass,
      fragments: const [
        WornItemIdentity(name: 'Facet of Courage'),
        WornItemIdentity(name: 'Facet of Sacrifice'),
      ],
    );
    expect(
      findMatchingSavedBuild(
        worn: other,
        savedBuilds: [saved],
        dimLoadoutFor: (_) => dim,
      ),
      isNull,
    );
  });

  test(
      'saved Stasis keeps element when DIM subclass is Voidwalker',
      () {
    final saved = MockBuild(
      id: 'stasis-vs-void',
      name: 'Stasis matrix',
      subclass: 'Stasis',
      exoticArmor: 'Osmiomancy Gloves',
      exoticWeapon: '',
      exoticWeaponSlot: null,
      slots: const [],
      loop: 'loop',
      artifact: const MockArtifact(name: '—', season: ''),
      setBonuses: const [],
      stats: const [],
      fragmentNames: const ['Whisper of Bonds'],
    );
    final dim = _dimLoadout(
      subclassHash: 9401,
      subclassName: 'Voidwalker',
      items: const [
        CachedDimItem(
          hash: 101,
          name: 'Osmiomancy Gloves',
          itemType: 'Gauntlets',
          tier: 'Exotic',
        ),
        CachedDimItem(
          hash: 102,
          name: 'Aion Helmet',
          itemType: 'Helmet',
          tier: 'Legendary',
        ),
        CachedDimItem(
          hash: 103,
          name: 'Aion Chest',
          itemType: 'Chest Armor',
          tier: 'Legendary',
        ),
        CachedDimItem(
          hash: 104,
          name: 'Aion Legs',
          itemType: 'Leg Armor',
          tier: 'Legendary',
        ),
        CachedDimItem(
          hash: 105,
          name: 'Aion Bond',
          itemType: 'Warlock Bond',
          tier: 'Legendary',
        ),
      ],
    );
    final fingerprint = wornLoadoutFromSavedBuild(
      build: saved,
      dimLoadout: dim,
    )!;
    expect(fingerprint.subclass.name, 'Stasis');

    final wornVoid = WornLoadout(
      armor: {
        'helmet': const WornItemIdentity(itemHash: 102, name: 'Aion Helmet'),
        'arms':
            const WornItemIdentity(itemHash: 101, name: 'Osmiomancy Gloves'),
        'chest': const WornItemIdentity(itemHash: 103, name: 'Aion Chest'),
        'legs': const WornItemIdentity(itemHash: 104, name: 'Aion Legs'),
        'class_item': const WornItemIdentity(itemHash: 105, name: 'Aion Bond'),
      },
      subclass: WornItemIdentity.fromName('Void'),
      fragments: const [WornItemIdentity(name: 'Whisper of Bonds')],
    );
    expect(
      findMatchingSavedBuild(
        worn: wornVoid,
        savedBuilds: [saved],
        dimLoadoutFor: (_) => dim,
      ),
      isNull,
    );
  });

  test(
      'Shadebinder DIM plugs with Whisper before index 7 include every Whisper',
      () {
    // Empty fragmentNames → DIM path. Shadebinder omits melee so the first
    // Whisper sits at index 6; splitSubclassPlugNames would drop it.
    final saved = MockBuild(
      id: 'shadebinder-whispers',
      name: 'Shadebinder matrix',
      subclass: 'Stasis',
      exoticArmor: 'Osmiomancy Gloves',
      exoticWeapon: '',
      exoticWeaponSlot: null,
      slots: const [],
      loop: 'loop',
      artifact: const MockArtifact(name: '—', season: ''),
      setBonuses: const [],
      stats: const [],
      fragmentNames: const [],
    );
    final dim = _dimLoadout(
      subclassHash: 91,
      subclassName: 'Shadebinder',
      items: const [
        CachedDimItem(
          hash: 101,
          name: 'Osmiomancy Gloves',
          itemType: 'Gauntlets',
          tier: 'Exotic',
        ),
        CachedDimItem(
          hash: 102,
          name: 'Aion Helmet',
          itemType: 'Helmet',
          tier: 'Legendary',
        ),
        CachedDimItem(
          hash: 103,
          name: 'Aion Chest',
          itemType: 'Chest Armor',
          tier: 'Legendary',
        ),
        CachedDimItem(
          hash: 104,
          name: 'Aion Legs',
          itemType: 'Leg Armor',
          tier: 'Legendary',
        ),
        CachedDimItem(
          hash: 105,
          name: 'Aion Bond',
          itemType: 'Warlock Bond',
          tier: 'Legendary',
        ),
      ],
      plugs: const [
        CachedDimNamedHash(hash: 1, name: 'Glacier Grenade'),
        CachedDimNamedHash(hash: 2, name: 'Healing Rift'),
        CachedDimNamedHash(hash: 3, name: 'Blink'),
        CachedDimNamedHash(hash: 4, name: 'Frostpulse'),
        CachedDimNamedHash(hash: 5, name: 'Bleak Watcher'),
        CachedDimNamedHash(hash: 6, name: 'Iceflare Bolts'),
        // Index 6 — first fragment; old split treated this as an aspect.
        CachedDimNamedHash(hash: 701, name: 'Whisper of Conduction'),
        CachedDimNamedHash(hash: 702, name: 'Whisper of Bonds'),
        CachedDimNamedHash(hash: 703, name: 'Whisper of Hedrons'),
      ],
    );
    final fingerprint = wornLoadoutFromSavedBuild(
      build: saved,
      dimLoadout: dim,
    )!;
    expect(
      fingerprint.fragments.map((f) => f.name).toSet(),
      {
        'Whisper of Conduction',
        'Whisper of Bonds',
        'Whisper of Hedrons',
      },
    );

    final worn = WornLoadout(
      armor: {
        'helmet': const WornItemIdentity(itemHash: 102, name: 'Aion Helmet'),
        'arms':
            const WornItemIdentity(itemHash: 101, name: 'Osmiomancy Gloves'),
        'chest': const WornItemIdentity(itemHash: 103, name: 'Aion Chest'),
        'legs': const WornItemIdentity(itemHash: 104, name: 'Aion Legs'),
        'class_item': const WornItemIdentity(itemHash: 105, name: 'Aion Bond'),
      },
      subclass: WornItemIdentity.fromName('Stasis'),
      fragments: const [
        WornItemIdentity(name: 'Whisper of Conduction'),
        WornItemIdentity(name: 'Whisper of Bonds'),
        WornItemIdentity(name: 'Whisper of Hedrons'),
      ],
    );
    expect(
      findMatchingSavedBuild(
        worn: worn,
        savedBuilds: [saved],
        dimLoadoutFor: (_) => dim,
      )?.id,
      'shadebinder-whispers',
    );

    final other = WornLoadout(
      armor: worn.armor,
      subclass: worn.subclass,
      fragments: const [
        WornItemIdentity(name: 'Whisper of Conduction'),
        WornItemIdentity(name: 'Whisper of Bonds'),
        WornItemIdentity(name: 'Whisper of Rending'),
      ],
    );
    expect(
      findMatchingSavedBuild(
        worn: other,
        savedBuilds: [saved],
        dimLoadoutFor: (_) => dim,
      ),
      isNull,
    );
  });

  test(
      'Prismatic DIM plugs keep only Facets; aspects and Transcendence excluded',
      () {
    final saved = MockBuild(
      id: 'prismatic-facets',
      name: 'Prismatic matrix',
      subclass: 'Prismatic',
      exoticArmor: 'Speakers Sight',
      exoticWeapon: '',
      exoticWeaponSlot: null,
      slots: const [],
      loop: 'loop',
      artifact: const MockArtifact(name: '—', season: ''),
      setBonuses: const [],
      stats: const [],
      fragmentNames: const [],
    );
    final dim = _dimLoadout(
      subclassHash: 92,
      subclassName: 'Prismatic',
      items: const [
        CachedDimItem(
          hash: 201,
          name: 'Speakers Sight',
          itemType: 'Helmet',
          tier: 'Exotic',
        ),
        CachedDimItem(
          hash: 202,
          name: 'Aion Gauntlets',
          itemType: 'Gauntlets',
          tier: 'Legendary',
        ),
        CachedDimItem(
          hash: 203,
          name: 'Aion Chest',
          itemType: 'Chest Armor',
          tier: 'Legendary',
        ),
        CachedDimItem(
          hash: 204,
          name: 'Aion Legs',
          itemType: 'Leg Armor',
          tier: 'Legendary',
        ),
        CachedDimItem(
          hash: 205,
          name: 'Aion Bond',
          itemType: 'Warlock Bond',
          tier: 'Legendary',
        ),
      ],
      plugs: const [
        // Transcendence + Prismatic grenade push aspects past index 7, so the
        // old splitSubclassPlugNames path would treat them as fragments.
        CachedDimNamedHash(hash: 1, name: 'Arc Soul'),
        CachedDimNamedHash(hash: 2, name: 'Healing Rift'),
        CachedDimNamedHash(hash: 3, name: 'Blink'),
        CachedDimNamedHash(hash: 4, name: 'Phoenix Dive'),
        CachedDimNamedHash(hash: 5, name: 'Ball Lightning'),
        CachedDimNamedHash(hash: 6, name: 'Transcendence'),
        CachedDimNamedHash(hash: 7, name: 'Freezing Singularity'),
        CachedDimNamedHash(hash: 8, name: 'Feed the Void'),
        CachedDimNamedHash(hash: 9, name: 'Hellion'),
        CachedDimNamedHash(hash: 801, name: 'Facet of Courage'),
        CachedDimNamedHash(hash: 802, name: 'Facet of Dawn'),
        CachedDimNamedHash(hash: 803, name: 'Facet of Hope'),
      ],
    );
    final fingerprint = wornLoadoutFromSavedBuild(
      build: saved,
      dimLoadout: dim,
    )!;
    expect(
      fingerprint.fragments.map((f) => f.name).toSet(),
      {
        'Facet of Courage',
        'Facet of Dawn',
        'Facet of Hope',
      },
    );
    expect(
      fingerprint.fragments.any((f) => f.name == 'Feed the Void'),
      isFalse,
    );
    expect(
      fingerprint.fragments.any((f) => f.name == 'Transcendence'),
      isFalse,
    );
    expect(
      fingerprint.fragments.any((f) => f.name == 'Freezing Singularity'),
      isFalse,
    );

    final worn = WornLoadout(
      armor: {
        'helmet':
            const WornItemIdentity(itemHash: 201, name: 'Speakers Sight'),
        'arms':
            const WornItemIdentity(itemHash: 202, name: 'Aion Gauntlets'),
        'chest': const WornItemIdentity(itemHash: 203, name: 'Aion Chest'),
        'legs': const WornItemIdentity(itemHash: 204, name: 'Aion Legs'),
        'class_item': const WornItemIdentity(itemHash: 205, name: 'Aion Bond'),
      },
      subclass: WornItemIdentity.fromName('Prismatic'),
      fragments: const [
        WornItemIdentity(name: 'Facet of Courage'),
        WornItemIdentity(name: 'Facet of Dawn'),
        WornItemIdentity(name: 'Facet of Hope'),
      ],
    );
    expect(
      findMatchingSavedBuild(
        worn: worn,
        savedBuilds: [saved],
        dimLoadoutFor: (_) => dim,
      )?.id,
      'prismatic-facets',
    );

    final other = WornLoadout(
      armor: worn.armor,
      subclass: worn.subclass,
      fragments: const [
        WornItemIdentity(name: 'Facet of Courage'),
        WornItemIdentity(name: 'Facet of Dawn'),
        WornItemIdentity(name: 'Facet of Sacrifice'),
      ],
    );
    expect(
      findMatchingSavedBuild(
        worn: other,
        savedBuilds: [saved],
        dimLoadoutFor: (_) => dim,
      ),
      isNull,
    );
  });

  test(
      'Empty Fragment Socket kept when catalog fragment hashes include it',
      () {
    final saved = MockBuild(
      id: 'empty-socket',
      name: 'Empty socket matrix',
      subclass: 'Solar',
      exoticArmor: 'Boots of the Assembler',
      exoticWeapon: '',
      exoticWeaponSlot: null,
      slots: const [],
      loop: 'loop',
      artifact: const MockArtifact(name: '—', season: ''),
      setBonuses: const [],
      stats: const [],
      fragmentNames: const [],
    );
    const emptyHash = 905001;
    final dim = _dimLoadout(
      subclassHash: 1,
      subclassName: 'Dawnblade',
      items: const [
        CachedDimItem(
          hash: 101,
          name: 'Boots of the Assembler',
          itemType: 'Helmet',
          tier: 'Exotic',
        ),
        CachedDimItem(
          hash: 102,
          name: 'Aion Gauntlets',
          itemType: 'Gauntlets',
          tier: 'Legendary',
        ),
        CachedDimItem(
          hash: 103,
          name: 'Aion Chest',
          itemType: 'Chest Armor',
          tier: 'Legendary',
        ),
        CachedDimItem(
          hash: 104,
          name: 'Aion Legs',
          itemType: 'Leg Armor',
          tier: 'Legendary',
        ),
        CachedDimItem(
          hash: 105,
          name: 'Aion Bond',
          itemType: 'Warlock Bond',
          tier: 'Legendary',
        ),
      ],
      plugs: const [
        CachedDimNamedHash(hash: 1, name: 'Celestial Fire'),
        CachedDimNamedHash(hash: 2, name: 'Healing Rift'),
        CachedDimNamedHash(hash: 3, name: 'Blink'),
        CachedDimNamedHash(hash: 4, name: 'Phoenix Dive'),
        CachedDimNamedHash(hash: 5, name: 'Heat Rises'),
        CachedDimNamedHash(hash: 6, name: 'Touch of Flame'),
        CachedDimNamedHash(hash: 7, name: 'Icarus Dash'),
        CachedDimNamedHash(hash: emptyHash, name: 'Empty Fragment Socket'),
        CachedDimNamedHash(hash: 555001, name: 'Ember of Ashes'),
      ],
    );
    final fingerprint = wornLoadoutFromSavedBuild(
      build: saved,
      dimLoadout: dim,
      fragmentPlugHashes: {emptyHash, 555001},
    )!;
    expect(
      fingerprint.fragments.map((f) => f.itemHash).toSet(),
      {emptyHash, 555001},
    );
    expect(
      fingerprint.fragments.any((f) => f.name == 'Empty Fragment Socket'),
      isTrue,
    );
  });

  test('manifestEquipmentBucketsFromRawTable keeps combat buckets only', () {
    final map = manifestEquipmentBucketsFromRawTable({
      '101': {
        'inventory': {'bucketTypeHash': 1498876634},
      },
      '102': {
        'inventory': {'bucketTypeHash': 3448274439},
      },
      '103': {
        // Subclass — must not be placed into armor/weapons.
        'inventory': {'bucketTypeHash': 3284755031},
      },
      '104': {
        'inventory': {'bucketTypeHash': 1585787867},
      },
    });
    expect(map[101], 1498876634);
    expect(map[102], 3448274439);
    expect(map.containsKey(103), isFalse);
    expect(map[104], 1585787867);
  });
}
