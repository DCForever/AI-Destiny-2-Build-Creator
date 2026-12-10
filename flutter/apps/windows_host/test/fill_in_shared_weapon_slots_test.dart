/// Fill In must reuse Builds #125 catalog/manifest weapon-slot resolution.
library;

import 'dart:math';

import 'package:destiny2_domain/destiny2_domain.dart';
import 'package:destiny2_windows_host/builds_mock/builds_mock_models.dart';
import 'package:destiny2_windows_host/fill_in/fill_in_cache_loader.dart';
import 'package:destiny2_windows_host/fill_in/fill_in_plan_one.dart';
import 'package:destiny2_windows_host/new_ui/detail/new_ui_fill_in_dry_run.dart';
import 'package:destiny2_windows_host/new_ui/detail/new_ui_fill_in_drawer.dart';
import 'package:flutter_test/flutter_test.dart';

/// Synthetic compiled DIM: weapon **categories** as itemType (real JSON shape).
CachedDimLoadout _categoryWeaponsLoadout({bool includeWeapons = true}) {
  return CachedDimLoadout(
    shareId: 'syn-fill-in-shared-weapons',
    name: 'Cenotaph Mask + Coldheart',
    classType: 2,
    items: [
      const CachedDimItem(
        hash: 1001,
        name: 'Cenotaph Mask',
        itemType: 'Helmet',
        tier: 'Exotic',
      ),
      if (includeWeapons) ...const [
        CachedDimItem(
          hash: 2001,
          name: 'Mint Retrograde',
          itemType: 'Hand Cannon',
          tier: 'Legendary',
        ),
        CachedDimItem(
          hash: 2002,
          name: 'Coldheart',
          itemType: 'Trace Rifle',
          tier: 'Exotic',
        ),
        CachedDimItem(
          hash: 2003,
          name: 'Refurbished A499',
          itemType: 'Linear Fusion Rifle',
          tier: 'Legendary',
        ),
      ],
    ],
    subclassPlugs: const [],
    mods: const [],
    artifactPerks: const [],
    exotic: const CachedDimExotic(
      hash: 1001,
      name: 'Cenotaph Mask',
      description: '',
    ),
  );
}

MockBuild _matrixArmorBuild() {
  return const MockBuild(
    id: 'matrix_cenotaph_fill',
    name: 'Cenotaph Mask + Coldheart',
    subclass: 'Void',
    exoticArmor: 'Cenotaph Mask',
    exoticWeapon: '',
    slots: [],
    loop: 'Cenotaph Mask + Coldheart · creator',
    artifact: MockArtifact(name: '—', season: '—'),
    setBonuses: [],
    stats: [],
    dimLink: 'https://dim.gg/syn-fill-in-shared-weapons/Cenotaph',
  );
}

const _catalogSlots = <int, String>{
  2001: 'Kinetic',
  2002: 'Energy',
  2003: 'Power',
};

List<FillInInventoryItem> _heldDimWeaponsInventory() {
  return const [
    FillInInventoryItem(
      instanceId: 'helm-exo',
      itemHash: 1001,
      name: 'Cenotaph Mask',
      slot: EquipmentSlot.helmet,
      isExotic: true,
      guardianClass: GuardianClass.warlock,
    ),
    FillInInventoryItem(
      instanceId: 'w-kin',
      itemHash: 2001,
      name: 'Mint Retrograde',
      slot: EquipmentSlot.primary,
      isExotic: false,
      guardianClass: null,
      weaponType: 'Hand Cannon',
      damageType: 'Kinetic',
    ),
    FillInInventoryItem(
      instanceId: 'w-ene',
      itemHash: 2002,
      name: 'Coldheart',
      slot: EquipmentSlot.special,
      isExotic: true,
      guardianClass: null,
      weaponType: 'Trace Rifle',
      damageType: 'Void',
    ),
    FillInInventoryItem(
      instanceId: 'w-pow',
      itemHash: 2003,
      name: 'Refurbished A499',
      slot: EquipmentSlot.heavy,
      isExotic: false,
      guardianClass: null,
      weaponType: 'Linear Fusion Rifle',
      damageType: 'Void',
    ),
  ];
}

List<FillInInventoryItem> _fillerWeaponsInventory() {
  return const [
    FillInInventoryItem(
      instanceId: 'helm-exo',
      itemHash: 1001,
      name: 'Cenotaph Mask',
      slot: EquipmentSlot.helmet,
      isExotic: true,
      guardianClass: GuardianClass.warlock,
    ),
    FillInInventoryItem(
      instanceId: 'w-randy',
      itemHash: 9101,
      name: "Randy's Throwing Knife",
      slot: EquipmentSlot.primary,
      isExotic: false,
      guardianClass: null,
      weaponType: 'Scout Rifle',
      damageType: 'Kinetic',
    ),
    FillInInventoryItem(
      instanceId: 'w-tatara',
      itemHash: 9102,
      name: 'Tatara Gaze',
      slot: EquipmentSlot.special,
      isExotic: false,
      guardianClass: null,
      weaponType: 'Sniper Rifle',
      damageType: 'Solar',
    ),
    FillInInventoryItem(
      instanceId: 'w-hook',
      itemHash: 9103,
      name: "Temptation's Hook",
      slot: EquipmentSlot.heavy,
      isExotic: false,
      guardianClass: null,
      weaponType: 'Sword',
      damageType: 'Arc',
    ),
  ];
}

FillInCacheLoader _loader(List<FillInInventoryItem> items) =>
    () async => FillInCacheLoadResult.ok(items);

List<FillInSlotDiff> _weaponDiffs(FillInPlanOneResult plan) {
  return [
    for (final d in plan.diffs)
      if (EquipmentSlot.weaponSlots.contains(d.slot)) d,
  ];
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  group('Fill In shared DIM weapon slot resolution', () {
    test(
      'category weapons + catalog → dry-run Keeps (fails without shared maps)',
      () async {
        final loadout = _categoryWeaponsLoadout();
        final build = _matrixArmorBuild();

        // origin/main path: planner without catalog maps still invents fills.
        final withoutMaps = await planFillInForBuild(
          build: build,
          loadCaches: _loader(_heldDimWeaponsInventory()),
          dimLoadout: loadout,
          random: Random(0),
        );
        if (withoutMaps == null) {
          fail('planFillInForBuild without catalog maps returned null');
        }
        final withoutWeaponDiffs = _weaponDiffs(withoutMaps);
        expect(
          withoutWeaponDiffs.any(
            (d) => d.currentLabel == kFillInNoWeaponInDimLink,
          ),
          isTrue,
          reason: 'without catalog maps Fill In must still miss category weapons',
        );

        final withMaps = await planFillInForBuild(
          build: build,
          loadCaches: _loader(_heldDimWeaponsInventory()),
          dimLoadout: loadout,
          catalogSlotByHash: _catalogSlots,
          random: Random(0),
        );
        if (withMaps == null) {
          fail('planFillInForBuild with catalog maps returned null');
        }
        final weaponDiffs = _weaponDiffs(withMaps);
        expect(
          {
            for (final d in weaponDiffs) d.slot: d.currentLabel,
          },
          equals({
            EquipmentSlot.primary: 'Mint Retrograde',
            EquipmentSlot.special: 'Coldheart',
            EquipmentSlot.heavy: 'Refurbished A499',
          }),
        );
        expect(
          weaponDiffs.every((d) => d.currentLabel != kFillInNoWeaponInDimLink),
          isTrue,
        );
        expect(weaponDiffs.every((d) => d.isHeld), isTrue);
        expect(weaponDiffs.every((d) => !d.wouldSubstitute), isTrue);

        final steps = newUiFillInDryRunSteps(
          build: withMaps.build,
          diffs: withMaps.diffs,
        );
        final weaponsStep = steps.singleWhere((s) => s.title == 'Weapons');
        expect(
          weaponsStep.items.map((i) => i.marker).toList(),
          everyElement(NewUiFillInDryRunMarker.keep),
        );
        expect(
          weaponsStep.items.any(
            (i) => i.text.contains(kFillInNoWeaponInDimLink),
          ),
          isFalse,
        );
      },
    );

    test(
      'no weapons in DIM link still proposes fills (No weapon in DIM link)',
      () async {
        final planned = await planFillInForBuild(
          build: _matrixArmorBuild(),
          loadCaches: _loader(_fillerWeaponsInventory()),
          dimLoadout: _categoryWeaponsLoadout(includeWeapons: false),
          catalogSlotByHash: _catalogSlots,
          random: Random(0),
        );
        if (planned == null) {
          fail('empty-weapons planFillInForBuild returned null');
        }
        final weaponDiffs = _weaponDiffs(planned);
        expect(
          weaponDiffs.map((d) => d.slot).toSet(),
          equals(EquipmentSlot.weaponSlots.toSet()),
        );
        expect(
          weaponDiffs.every(
            (d) => d.currentLabel == kFillInNoWeaponInDimLink,
          ),
          isTrue,
        );
        expect(weaponDiffs.every((d) => d.wouldSubstitute), isTrue);
        expect(
          {
            for (final d in weaponDiffs) d.slot: d.substituteLabel,
          },
          equals({
            EquipmentSlot.primary: "Randy's Throwing Knife",
            EquipmentSlot.special: 'Tatara Gaze',
            EquipmentSlot.heavy: "Temptation's Hook",
          }),
        );

        final steps = newUiFillInDryRunSteps(
          build: planned.build,
          diffs: planned.diffs,
        );
        final weaponsStep = steps.singleWhere((s) => s.title == 'Weapons');
        expect(
          weaponsStep.items.any(
            (i) => i.text.contains(kFillInNoWeaponInDimLink),
          ),
          isTrue,
        );
        expect(
          weaponsStep.items.map((i) => i.marker).toList(),
          everyElement(NewUiFillInDryRunMarker.change),
        );
      },
    );

    test('Apply to build stays draft-only for kept DIM weapons', () async {
      final planned = await planFillInForBuild(
        build: _matrixArmorBuild(),
        loadCaches: _loader(_heldDimWeaponsInventory()),
        dimLoadout: _categoryWeaponsLoadout(),
        catalogSlotByHash: _catalogSlots,
        random: Random(0),
      );
      if (planned == null) {
        fail('kept-weapons planFillInForBuild returned null');
      }
      // planFillInForBuild never writes Bungie; Apply path only mutates the
      // MockBuild draft via applyFillInDiffsToBuild (covered elsewhere).
      expect(planned.diffs.where((d) => d.wouldSubstitute), isEmpty);
      expect(
        {
          for (final s in planned.build.slots)
            if (s.slot == 'primary' ||
                s.slot == 'special' ||
                s.slot == 'heavy')
              s.slot: s.pieceName,
        },
        equals({
          'primary': 'Mint Retrograde',
          'special': 'Coldheart',
          'heavy': 'Refurbished A499',
        }),
      );
    });
  });
}
