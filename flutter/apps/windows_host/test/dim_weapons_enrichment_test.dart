import 'package:destiny2_domain/destiny2_domain.dart';
import 'package:destiny2_windows_host/builds_mock/builds_mock_derived_name.dart';
import 'package:destiny2_windows_host/builds_mock/builds_mock_models.dart';
import 'package:destiny2_windows_host/builds_mock/builds_mock_presentation.dart';
import 'package:destiny2_windows_host/fill_in/fill_in_build_mapper.dart';
import 'package:destiny2_windows_host/new_ui/builds/new_ui_build_card.dart';
import 'package:destiny2_windows_host/new_ui/detail/new_ui_weapons_tab.dart';
import 'package:destiny2_windows_host/new_ui/theme/new_ui_tokens.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

/// Synthetic compiled DIM loadout: weapon **categories** as itemType (real
/// dim-loadouts.json shape), not Kinetic Weapons bucket labels.
CachedDimLoadout _categoryWeaponsLoadout({bool includeWeapons = true}) {
  return CachedDimLoadout(
    shareId: 'syn-cenotaph-weapons',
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
          name: 'Fatebringer',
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
          name: 'Cataclysmic',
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
    id: 'matrix_cenotaph',
    name: 'Cenotaph Mask + Coldheart',
    subclass: 'Void',
    exoticArmor: 'Cenotaph Mask',
    exoticWeapon: '',
    slots: [],
    loop: 'Cenotaph Mask + Coldheart · creator',
    artifact: MockArtifact(name: '—', season: '—'),
    setBonuses: [],
    stats: [],
    dimLink: 'https://dim.gg/syn-cenotaph-weapons/Cenotaph',
  );
}

const _catalogSlots = <int, String>{
  2001: 'Kinetic',
  2002: 'Energy',
  2003: 'Power',
};

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  group('enrichMockBuildFromDimLoadout category weapons', () {
    test(
      'catalog slots yield kinetic/energy/power + exotic weapon',
      () {
        final enriched = enrichMockBuildFromDimLoadout(
          _matrixArmorBuild(),
          loadout: _categoryWeaponsLoadout(),
          catalogSlotByHash: _catalogSlots,
        );
        expect(
          enriched.slots.singleWhere((s) => s.slot == 'primary').pieceName,
          'Fatebringer',
        );
        expect(
          enriched.slots.singleWhere((s) => s.slot == 'special').pieceName,
          'Coldheart',
        );
        expect(
          enriched.slots.singleWhere((s) => s.slot == 'heavy').pieceName,
          'Cataclysmic',
        );
        expect(enriched.exoticWeapon, 'Coldheart');
        expect(enriched.exoticWeaponSlot, 'special');

        final rows = buildsMockWeaponRows(build: enriched);
        expect(rows.map((r) => r.itemName).toList(), [
          'Fatebringer',
          'Coldheart',
          'Cataclysmic',
        ]);
        expect(
          rows.singleWhere((r) => r.slotLabel == 'Energy').isExotic,
          isTrue,
        );
      },
    );

    test('without catalog slots weapons stay missing (main regression)', () {
      final enriched = enrichMockBuildFromDimLoadout(
        _matrixArmorBuild(),
        loadout: _categoryWeaponsLoadout(),
      );
      expect(
        enriched.slots.where((s) => s.slot == 'primary' || s.slot == 'special' || s.slot == 'heavy'),
        isEmpty,
      );
      expect(enriched.exoticWeapon, '');
      final rows = buildsMockWeaponRows(build: enriched);
      expect(
        rows.map((r) => r.itemName).toSet(),
        equals({'Not in DIM link'}),
      );
    });

    test('no weapons in DIM link still yields Not in DIM link', () {
      final enriched = enrichMockBuildFromDimLoadout(
        _matrixArmorBuild(),
        loadout: _categoryWeaponsLoadout(includeWeapons: false),
        catalogSlotByHash: _catalogSlots,
      );
      final rows = buildsMockWeaponRows(build: enriched);
      expect(rows, hasLength(3));
      expect(rows.every((r) => r.itemName == 'Not in DIM link'), isTrue);
      expect(enriched.exoticWeapon.isEmpty, isTrue);
    });
  });

  group('widget: weapons detail + grid exotic', () {
    testWidgets('Weapons tab shows names from enriched loadout', (tester) async {
      final enriched = enrichMockBuildFromDimLoadout(
        _matrixArmorBuild(),
        loadout: _categoryWeaponsLoadout(),
        catalogSlotByHash: _catalogSlots,
      );
      await tester.pumpWidget(
        MaterialApp(
          theme: ThemeData(
            brightness: Brightness.dark,
            extensions: const <ThemeExtension<dynamic>>[NewUiTokens.dark],
          ),
          home: Scaffold(
            body: NewUiWeaponsTab(
              loadout: enriched,
              rankBySynergy: false,
              onSynergyChanged: (_) {},
            ),
          ),
        ),
      );
      await tester.pump();
      expect(find.text('Fatebringer'), findsWidgets);
      expect(find.text('Coldheart'), findsWidgets);
      expect(find.text('Cataclysmic'), findsWidgets);
      expect(find.text('Not in DIM link'), findsNothing);
    });

    testWidgets('grid card shows exotic weapon name from enrichment',
        (tester) async {
      final enriched = enrichMockBuildFromDimLoadout(
        _matrixArmorBuild(),
        loadout: _categoryWeaponsLoadout(),
        catalogSlotByHash: _catalogSlots,
      );
      const derived = BuildsMockDerivedName(
        classLabel: 'Warlock',
        elementLabel: 'Void',
        superLabel: null,
        exoticArmor: 'Cenotaph Mask',
        exoticWeapon: 'Coldheart',
        synergy: null,
        duplicateSuffix: null,
        sourceName: 'Cenotaph Mask + Coldheart',
      );
      await tester.pumpWidget(
        MaterialApp(
          theme: ThemeData(
            brightness: Brightness.dark,
            extensions: const <ThemeExtension<dynamic>>[NewUiTokens.dark],
          ),
          home: Scaffold(
            body: SizedBox(
              width: 360,
              height: 280,
              child: NewUiBuildCard(
                loadout: enriched,
                derivedName: derived,
              ),
            ),
          ),
        ),
      );
      await tester.pump();
      expect(find.text('Coldheart'), findsOneWidget);
      expect(find.text('—'), findsNothing);
    });
  });
}
