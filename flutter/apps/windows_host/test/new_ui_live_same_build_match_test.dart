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
    expect(fingerprint, isNot(equals(null)));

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
}
