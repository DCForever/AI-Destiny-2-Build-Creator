import 'package:destiny2_domain/destiny2_domain.dart';
import 'package:destiny2_windows_host/builds_mock/builds_mock_models.dart';
import 'package:destiny2_windows_host/builds_mock/builds_mock_page_place_mods.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  const build = MockBuild(
    id: 'b1',
    name: 'Source',
    subclass: 'Solar',
    exoticArmor: '',
    exoticWeapon: '',
    slots: [
      MockSlotAssignment(slot: 'helmet', setId: 'a', pieceName: 'Helm'),
      MockSlotAssignment(slot: 'arms', setId: 'a', pieceName: 'Arms'),
    ],
    loop: '',
    artifact: MockArtifact(name: '—', season: '—'),
    setBonuses: [],
    stats: [],
  );

  test('places by ModRecord slotCategory hash map (no Unplaced)', () {
    final placed = placeDimMods(
      mods: const [
        CachedDimNamedHash(hash: 11, name: 'Ashes to Assets'),
        CachedDimNamedHash(hash: 22, name: 'Powerful Friends'),
        CachedDimNamedHash(hash: 33, name: 'Heavy Handed'),
      ],
      build: build,
      slotCategoryByModHash: const {
        11: 'helmet',
        22: 'arms',
        33: 'chest',
      },
    );
    expect(placed.unplaced, isEmpty);
    expect(placed.bySlot['helmet'], ['Ashes to Assets']);
    expect(placed.bySlot['arms'], ['Powerful Friends']);
    expect(placed.bySlot['chest'], ['Heavy Handed']);
  });

  test('synthetic DIM mods for all five armor slots resolve without guessed',
      () {
    final placed = placeDimMods(
      mods: const [
        CachedDimNamedHash(hash: 101, name: 'Ashes to Assets'),
        CachedDimNamedHash(hash: 102, name: 'Focusing Strike'),
        CachedDimNamedHash(hash: 103, name: 'Harmonic Resistance'),
        CachedDimNamedHash(hash: 104, name: 'Invigoration'),
        CachedDimNamedHash(hash: 105, name: 'Powerful Attraction'),
      ],
      build: build,
      slotCategoryByModHash: const {
        101: 'helmet',
        102: 'arms',
        103: 'chest',
        104: 'legs',
        105: 'classItem',
      },
    );
    expect(placed.unplaced, isEmpty);
    expect(placed.bySlot['helmet'], ['Ashes to Assets']);
    expect(placed.bySlot['arms'], ['Focusing Strike']);
    expect(placed.bySlot['chest'], ['Harmonic Resistance']);
    expect(placed.bySlot['legs'], ['Invigoration']);
    expect(placed.bySlot['class_item'], ['Powerful Attraction']);
    expect(placed.bySlot['general'], isEmpty);
    for (final list in placed.bySlot.values) {
      for (final label in list) {
        expect(label, isNot(contains('slot guessed')));
      }
    }
  });

  test('catalog general / tuning land in general without guessed note', () {
    final placed = placeDimMods(
      mods: const [
        CachedDimNamedHash(hash: 99, name: 'Time Dilation'),
        CachedDimNamedHash(hash: 98, name: 'Armor Charge Tuning'),
      ],
      build: build,
      slotCategoryByModHash: const {
        99: 'general',
        98: 'tuning',
      },
    );
    expect(placed.unplaced, isEmpty);
    expect(placed.bySlot['general'], ['Time Dilation', 'Armor Charge Tuning']);
    expect(placed.bySlot['class_item'], isEmpty);
    for (final label in placed.bySlot['general']!) {
      expect(label, isNot(contains('slot guessed')));
    }
  });

  test('genuinely no slot data is marked guessed without inventing a piece',
      () {
    final placed = placeDimMods(
      mods: const [
        CachedDimNamedHash(hash: 77, name: 'Mystery Plug'),
      ],
      build: build,
    );
    expect(placed.unplaced, isEmpty);
    expect(placed.bySlot['general']!.single, 'Mystery Plug (slot guessed)');
    expect(placed.bySlot['helmet'], isEmpty);
    expect(placed.bySlot['arms'], isEmpty);
    expect(placed.bySlot['chest'], isEmpty);
    expect(placed.bySlot['legs'], isEmpty);
    expect(placed.bySlot['class_item'], isEmpty);
  });

  test('unique name map recovers slot when hash is missing from store', () {
    final placed = placeDimMods(
      mods: const [
        CachedDimNamedHash(hash: 999001, name: 'Ashes to Assets'),
      ],
      build: build,
      slotCategoryByModName: const {'ashes to assets': 'helmet'},
    );
    expect(placed.bySlot['helmet'], ['Ashes to Assets']);
    expect(placed.bySlot['helmet']!.single, isNot(contains('slot guessed')));
  });

  test('name heuristic without catalog still avoids Unplaced', () {
    final placed = placeDimMods(
      mods: const [
        CachedDimNamedHash(hash: 1, name: 'Helmet Targeting'),
      ],
      build: build,
    );
    expect(placed.unplaced, isEmpty);
    expect(placed.bySlot['helmet']!.single, contains('Helmet Targeting'));
    expect(placed.bySlot['helmet']!.single, contains('slot guessed'));
  });
}
