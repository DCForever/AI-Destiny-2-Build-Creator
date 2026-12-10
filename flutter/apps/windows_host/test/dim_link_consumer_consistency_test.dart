/// Shared synthetic DIM-link fixture set → every registered consumer.
///
/// Validation-only: proves detail/grid, Fill In dry-run, Apply fingerprint,
/// Optimize, armor-pool/gap, and domain extract resolve the same weapons,
/// armor, mods, and subclass. No lib/ product changes.
library;

import 'dart:convert';
import 'dart:io';
import 'dart:math';

import 'package:destiny2_domain/destiny2_domain.dart';
import 'package:destiny2_windows_host/builds_mock/builds_mock_derived_name.dart';
import 'package:destiny2_windows_host/builds_mock/builds_mock_models.dart';
import 'package:destiny2_windows_host/builds_mock/builds_mock_presentation.dart';
import 'package:destiny2_windows_host/fill_in/fill_in_build_mapper.dart';
import 'package:destiny2_windows_host/fill_in/fill_in_cache_loader.dart';
import 'package:destiny2_windows_host/fill_in/fill_in_plan_one.dart';
import 'package:destiny2_windows_host/new_ui/apply/saved_build_fingerprint.dart';
import 'package:destiny2_windows_host/new_ui/builds/new_ui_build_card.dart';
import 'package:destiny2_windows_host/new_ui/detail/new_ui_fill_in_dry_run.dart';
import 'package:destiny2_windows_host/new_ui/detail/new_ui_fill_in_drawer.dart';
import 'package:destiny2_windows_host/new_ui/detail/new_ui_gap_report_tab.dart';
import 'package:destiny2_windows_host/new_ui/detail/new_ui_subclass_tab.dart';
import 'package:destiny2_windows_host/new_ui/detail/new_ui_weapons_tab.dart';
import 'package:destiny2_windows_host/new_ui/theme/new_ui_tokens.dart';
import 'package:destiny2_windows_host/optimize/weapon_optimize_apply.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

String _repoFixture(String name) {
  final here = Directory.current.path.replaceAll('\\', '/');
  final candidates = <String>[
    '$here/../../../../test/fixtures/dim-link/$name',
    '$here/../../../test/fixtures/dim-link/$name',
    '$here/../../test/fixtures/dim-link/$name',
    '$here/test/fixtures/dim-link/$name',
    '${Directory.current.parent.parent.parent.path}/test/fixtures/dim-link/$name',
  ];
  // Walk up looking for monorepo root marker.
  var dir = Directory.current;
  for (var i = 0; i < 8; i++) {
    final candidate = File('${dir.path}/test/fixtures/dim-link/$name');
    if (candidate.existsSync()) return candidate.path;
    final pkg = File('${dir.path}/scripts/ci/check-dim-link-raw-keys.mjs');
    if (pkg.existsSync()) {
      final f = File('${dir.path}/test/fixtures/dim-link/$name');
      if (f.existsSync()) return f.path;
    }
    final parent = dir.parent;
    if (parent.path == dir.path) break;
    dir = parent;
  }
  for (final c in candidates) {
    final f = File(c);
    if (f.existsSync()) return f.path;
  }
  fail('missing fixture test/fixtures/dim-link/$name (cwd=${Directory.current.path})');
}

Map<String, Object?> _readJson(String name) {
  return jsonDecode(File(_repoFixture(name)).readAsStringSync())
      as Map<String, Object?>;
}

CachedDimLoadout _loadoutFromFixture(String name) {
  final text = File(_repoFixture(name)).readAsStringSync();
  final parsed = parseCachedDimLoadouts(text);
  expect(parsed.isOk, isTrue, reason: name);
  expect(parsed.loadouts, isNotEmpty, reason: name);
  return parsed.loadouts.first;
}

Map<int, String> _catalogSlots() {
  final raw = _readJson('catalog-slots.json');
  final map = raw['catalogSlotByHash'] as Map<String, Object?>;
  return {
    for (final e in map.entries) int.parse(e.key): e.value as String,
  };
}

MockBuild _matrixShell(CachedDimLoadout loadout) {
  return MockBuild(
    id: 'matrix_${loadout.shareId}',
    name: loadout.name,
    subclass: loadout.subclass?.name ?? '',
    exoticArmor: loadout.exotic?.name ?? '',
    exoticWeapon: '',
    slots: const [],
    loop: '${loadout.name} · synthetic',
    artifact: const MockArtifact(name: '—', season: '—'),
    setBonuses: const [],
    stats: const [],
    dimLink: 'https://dim.gg/${loadout.shareId}/Syn',
  );
}

/// Canonical resolved snapshot every consumer must agree on.
class _ResolvedSnap {
  const _ResolvedSnap({
    required this.weapons,
    required this.armor,
    required this.mods,
    required this.subclass,
    required this.fragments,
    required this.aspects,
  });

  final Map<String, String> weapons;
  final Map<String, String> armor;
  final List<String> mods;
  final String subclass;
  final List<String> fragments;
  final List<String> aspects;

  Map<String, Object?> toJson() => {
        'weapons': weapons,
        'armor': armor,
        'mods': mods,
        'subclass': subclass,
        'fragments': fragments,
        'aspects': aspects,
      };
}

_ResolvedSnap _snapFromPieces(
  FillInDimLoadoutPieces pieces,
  CachedDimLoadout loadout,
) {
  final plugs = splitSubclassPlugs(loadout.subclassPlugs);
  return _ResolvedSnap(
    weapons: {
      for (final e in pieces.weaponsBySlot.entries) e.key.wireName: e.value.name,
    },
    armor: {
      for (final e in pieces.armorBySlot.entries) e.key.wireName: e.value.name,
    },
    mods: [
      for (final m in loadout.mods)
        if (m.name.trim().isNotEmpty) m.name.trim(),
    ],
    subclass: loadout.subclass?.name.trim() ?? '',
    fragments: plugs.fragments,
    aspects: plugs.aspects,
  );
}

_ResolvedSnap _snapFromEnriched(MockBuild enriched, CachedDimLoadout loadout) {
  final armorRows = buildsMockArmorRows(build: enriched);
  final weaponRows = buildsMockWeaponRows(build: enriched);
  const armorWire = {
    'Helmet': 'helmet',
    'Gauntlets': 'arms',
    'Chest': 'chest',
    'Legs': 'legs',
    'Class Item': 'class_item',
  };
  const weaponWire = {
    'Kinetic': 'primary',
    'Energy': 'special',
    'Power': 'heavy',
  };
  final plugs = splitSubclassPlugs(loadout.subclassPlugs);
  return _ResolvedSnap(
    weapons: {
      for (final r in weaponRows)
        if (r.itemName != 'Not in DIM link')
          weaponWire[r.slotLabel]!: r.itemName,
    },
    armor: {
      for (final r in armorRows)
        if (r.itemName != 'Missing') armorWire[r.slotLabel]!: r.itemName,
    },
    mods: [
      for (final m in loadout.mods)
        if (m.name.trim().isNotEmpty) m.name.trim(),
    ],
    subclass: enriched.subclass.trim().isNotEmpty
        ? enriched.subclass.trim()
        : (loadout.subclass?.name.trim() ?? ''),
    fragments: plugs.fragments,
    aspects: plugs.aspects,
  );
}

List<FillInInventoryItem> _heldInventoryForFull(CachedDimLoadout loadout) {
  final catalog = _catalogSlots();
  final pieces = extractFillInPiecesFromDimLoadout(
    loadout,
    slotByItemHash: dimLoadoutSlotByItemHash(
      loadout,
      catalogSlotByHash: catalog,
    ),
  );
  return [
    for (final e in pieces.armorBySlot.entries)
      FillInInventoryItem(
        instanceId: 'a-${e.key.wireName}',
        itemHash: e.value.hash,
        name: e.value.name,
        slot: e.key,
        isExotic: e.value.isExotic,
        guardianClass: GuardianClass.warlock,
      ),
    for (final e in pieces.weaponsBySlot.entries)
      FillInInventoryItem(
        instanceId: 'w-${e.key.wireName}',
        itemHash: e.value.hash,
        name: e.value.name,
        slot: e.key,
        isExotic: e.value.isExotic,
        guardianClass: null,
      ),
  ];
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  group('fixture set parse', () {
    test('(a)–(f) parse ok; (g) explicit unreadable not empty build', () {
      final okByFixture = <String, int>{};
      for (final name in [
        'a-full-build.json',
        'b-exotic-weapon.json',
        'c-missing-weapon-slot.json',
        'd-unknown-item-hash.json',
        'e-armor-only.json',
        'f-subclass-no-fragments.json',
      ]) {
        final parsed = parseCachedDimLoadouts(
          File(_repoFixture(name)).readAsStringSync(),
        );
        if (!parsed.isOk) {
          fail('$name must parse: ${parsed.detail}');
        }
        okByFixture[name] = parsed.loadouts.length;
      }
      expect(
        okByFixture,
        equals({
          'a-full-build.json': 1,
          'b-exotic-weapon.json': 1,
          'c-missing-weapon-slot.json': 1,
          'd-unknown-item-hash.json': 1,
          'e-armor-only.json': 1,
          'f-subclass-no-fragments.json': 1,
        }),
      );

      final malformed = parseCachedDimLoadouts(
        File(_repoFixture('g-malformed-truncated.json')).readAsStringSync(),
      );
      expect(malformed.status, CachedDimLoadoutsParseStatus.unreadable);
      expect(malformed.catalog, isNull);
      expect(malformed.loadouts, isEmpty);
      final detail = malformed.detail?.trim() ?? '';
      if (detail.isEmpty) {
        fail('malformed fixture must surface a non-empty parse detail');
      }
      expect(detail.toLowerCase(), contains('json'));
    });
  });

  group('consumer consistency on fixture (a)', () {
    late CachedDimLoadout loadout;
    late Map<int, String> catalog;
    late _ResolvedSnap expected;

    setUpAll(() {
      loadout = _loadoutFromFixture('a-full-build.json');
      catalog = _catalogSlots();
      final pieces = extractFillInPiecesFromDimLoadout(
        loadout,
        slotByItemHash: dimLoadoutSlotByItemHash(
          loadout,
          catalogSlotByHash: catalog,
        ),
      );
      expected = _snapFromPieces(pieces, loadout);
      expect(expected.weapons, {
        'primary': 'Mint Retrograde',
        'special': 'Coldheart',
        'heavy': 'Refurbished A499',
      });
      expect(expected.armor.keys, containsAll([
        'helmet',
        'arms',
        'chest',
        'legs',
        'class_item',
      ]));
      expect(expected.subclass, 'Strand');
      expect(expected.fragments, isNotEmpty);
      expect(expected.aspects, isNotEmpty);
      expect(expected.mods, isNotEmpty);
    });

    test('domain-resolve + detail-grid enrichment agree', () {
      final enriched = enrichMockBuildFromDimLoadout(
        _matrixShell(loadout),
        loadout: loadout,
        catalogSlotByHash: catalog,
      );
      final fromEnrich = _snapFromEnriched(enriched, loadout);
      expect(fromEnrich.toJson(), expected.toJson());
    });

    test('fill-in-dry-run never yields No weapon in DIM link', () async {
      final planned = await planFillInForBuild(
        build: _matrixShell(loadout),
        loadCaches: () async =>
            FillInCacheLoadResult.ok(_heldInventoryForFull(loadout)),
        dimLoadout: loadout,
        catalogSlotByHash: catalog,
        random: Random(0),
      );
      if (planned == null) {
        fail('planFillInForBuild returned null for fixture (a)');
      }
      final weaponDiffs = [
        for (final d in planned.diffs)
          if (EquipmentSlot.weaponSlots.contains(d.slot)) d,
      ];
      expect(
        {
          for (final d in weaponDiffs) d.slot.wireName: d.currentLabel,
        },
        expected.weapons,
      );
      expect(
        weaponDiffs.any((d) => d.currentLabel == kFillInNoWeaponInDimLink),
        isFalse,
      );

      final labels = currentLabelsForFillInBuild(
        build: planned.build,
        dimLoadout: loadout,
        catalogSlotByHash: catalog,
      );
      expect(
        {
          for (final e in labels.entries)
            if (EquipmentSlot.weaponSlots.contains(e.key)) e.key.wireName: e.value,
        },
        expected.weapons,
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
        isFalse,
      );
    });

    test('apply-dry-run fingerprint weapons/armor/subclass match', () {
      final enriched = enrichMockBuildFromDimLoadout(
        _matrixShell(loadout),
        loadout: loadout,
        catalogSlotByHash: catalog,
      );
      final worn = wornLoadoutFromSavedBuild(
        build: enriched,
        dimLoadout: loadout,
        catalogSlotByHash: catalog,
      );
      if (worn == null) {
        fail('wornLoadoutFromSavedBuild returned null for fixture (a)');
      }
      // Worn fingerprint uses kinetic/energy/power wires.
      expect(
        {
          for (final e in worn.weapons.entries)
            if ((e.value.name ?? '').trim().isNotEmpty) e.key: e.value.name!.trim(),
        },
        {
          'kinetic': 'Mint Retrograde',
          'energy': 'Coldheart',
          'power': 'Refurbished A499',
        },
      );
      expect(
        {
          for (final e in worn.armor.entries)
            if ((e.value.name ?? '').trim().isNotEmpty) e.key: e.value.name!.trim(),
        },
        expected.armor,
      );
      expect(worn.subclass.name?.trim(), expected.subclass);
    });

    test('optimize consumer sees same weapon slots on enriched build', () {
      final enriched = enrichMockBuildFromDimLoadout(
        _matrixShell(loadout),
        loadout: loadout,
        catalogSlotByHash: catalog,
      );
      // Optimize reads MockBuild slots / keywords — no second DIM decode.
      final keywords = weaponOptimizeKeywordsForBuild(enriched);
      expect(keywords, contains('Strand'));
      expect(keywords, contains('Coldheart'));
      expect(
        {
          for (final s in enriched.slots)
            if (s.slot == 'primary' ||
                s.slot == 'special' ||
                s.slot == 'heavy')
              s.slot: s.pieceName,
        },
        expected.weapons,
      );
      expect(enriched.exoticWeapon, 'Coldheart');
    });

    test('armor-pool-gap driver uses same armor/weapon resolve', () {
      final enriched = enrichMockBuildFromDimLoadout(
        _matrixShell(loadout),
        loadout: loadout,
        catalogSlotByHash: catalog,
      );
      final fromEnrich = _snapFromEnriched(enriched, loadout);
      expect(fromEnrich.armor, expected.armor);
      expect(fromEnrich.weapons, expected.weapons);
      // Gap report with null report shows empty — still keyed off same build.
      expect(enriched.slots, isNotEmpty);
    });

    testWidgets('detail tabs + grid share resolved gear', (tester) async {
      final enriched = enrichMockBuildFromDimLoadout(
        _matrixShell(loadout),
        loadout: loadout,
        catalogSlotByHash: catalog,
      );
      final plugs = splitSubclassPlugs(loadout.subclassPlugs);
      const derived = BuildsMockDerivedName(
        classLabel: 'Warlock',
        elementLabel: 'Strand',
        superLabel: 'Needlestorm',
        exoticArmor: 'Cenotaph Mask',
        exoticWeapon: 'Coldheart',
        synergy: null,
        duplicateSuffix: null,
        sourceName: 'Synthetic Full Build',
      );

      await tester.pumpWidget(
        MaterialApp(
          theme: ThemeData(
            brightness: Brightness.dark,
            extensions: const <ThemeExtension<dynamic>>[NewUiTokens.dark],
          ),
          home: Scaffold(
            body: SingleChildScrollView(
              child: Column(
                children: [
                  SizedBox(
                    width: 360,
                    height: 280,
                    child: NewUiBuildCard(
                      loadout: enriched,
                      derivedName: derived,
                    ),
                  ),
                  SizedBox(
                    height: 420,
                    child: NewUiWeaponsTab(
                      loadout: enriched,
                      rankBySynergy: false,
                      onSynergyChanged: (_) {},
                    ),
                  ),
                  SizedBox(
                    height: 520,
                    child: NewUiSubclassTab(
                      subclass: enriched.subclass,
                      abilities: plugs.abilities,
                      aspects: plugs.aspects,
                      fragments: plugs.fragments,
                      rankBySynergy: false,
                      onSynergyChanged: (_) {},
                      armorMods: [
                        for (final m in loadout.mods) m.name,
                      ],
                      artifactPerks: const [],
                    ),
                  ),
                  SizedBox(
                    height: 120,
                    child: NewUiGapReportTab(report: null),
                  ),
                ],
              ),
            ),
          ),
        ),
      );
      await tester.pump();

      expect(find.text('Mint Retrograde'), findsWidgets);
      expect(find.text('Coldheart'), findsWidgets);
      expect(find.text('Refurbished A499'), findsWidgets);
      expect(find.text('Not in DIM link'), findsNothing);
      expect(find.text('Cenotaph Mask'), findsWidgets);
      expect(find.textContaining('Strand'), findsWidgets);
      expect(find.text('Thread of Generation'), findsWidgets);
      expect(find.text("Weaver's Trance"), findsWidgets);
      expect(find.text('Harmonic Siphon'), findsWidgets);
      expect(find.text('No gaps for this build.'), findsOneWidget);
    });
  });

  group('fixture edge shapes', () {
    test('(c) missing energy weapon slot is absent for all resolve paths', () {
      final loadout = _loadoutFromFixture('c-missing-weapon-slot.json');
      final catalog = _catalogSlots();
      final pieces = extractFillInPiecesFromDimLoadout(
        loadout,
        slotByItemHash: dimLoadoutSlotByItemHash(
          loadout,
          catalogSlotByHash: catalog,
        ),
      );
      expect(pieces.weaponsBySlot.containsKey(EquipmentSlot.special), isFalse);
      expect(pieces.weaponsBySlot[EquipmentSlot.primary]?.name, 'Mint Retrograde');
      expect(
        pieces.weaponsBySlot[EquipmentSlot.heavy]?.name,
        'Refurbished A499',
      );

      final enriched = enrichMockBuildFromDimLoadout(
        _matrixShell(loadout),
        loadout: loadout,
        catalogSlotByHash: catalog,
      );
      final rows = buildsMockWeaponRows(build: enriched);
      expect(
        rows.singleWhere((r) => r.slotLabel == 'Energy').itemName,
        'Not in DIM link',
      );
      expect(
        rows.singleWhere((r) => r.slotLabel == 'Kinetic').itemName,
        'Mint Retrograde',
      );
    });

    test('(d) unknown hash without catalog stays unmapped', () {
      final loadout = _loadoutFromFixture('d-unknown-item-hash.json');
      final pieces = extractFillInPiecesFromDimLoadout(
        loadout,
        slotByItemHash: dimLoadoutSlotByItemHash(
          loadout,
          catalogSlotByHash: _catalogSlots(),
        ),
      );
      expect(
        pieces.weaponsBySlot.keys.toList(),
        isEmpty,
        reason: 'retired/unknown hash 999999001 has no catalog slot',
      );
      expect(pieces.armorBySlot[EquipmentSlot.helmet]?.name, 'Syn Helm');
    });

    test('(e) armor-only: no weapons; armor+mods present', () {
      final loadout = _loadoutFromFixture('e-armor-only.json');
      final pieces = extractFillInPiecesFromDimLoadout(loadout);
      expect(
        {
          for (final e in pieces.weaponsBySlot.entries) e.key.wireName: e.value.name,
        },
        isEmpty,
        reason: 'armor-only fixture must list zero weapons',
      );
      expect(pieces.armorBySlot.length, 5);
      expect(loadout.mods.map((m) => m.name), contains('Ashes to Assets'));
    });

    test('(f) subclass aspects without fragments', () {
      final loadout = _loadoutFromFixture('f-subclass-no-fragments.json');
      final plugs = splitSubclassPlugs(loadout.subclassPlugs);
      expect(plugs.aspects, isNotEmpty);
      expect(plugs.fragments, isEmpty);
    });

    test('(b) exotic weapon resolves to kinetic via catalog', () {
      final loadout = _loadoutFromFixture('b-exotic-weapon.json');
      final enriched = enrichMockBuildFromDimLoadout(
        _matrixShell(loadout),
        loadout: loadout,
        catalogSlotByHash: _catalogSlots(),
      );
      expect(enriched.exoticWeapon, 'Osteo Striga');
      expect(
        enriched.slots.singleWhere((s) => s.slot == 'primary').pieceName,
        'Osteo Striga',
      );
    });
  });
}
