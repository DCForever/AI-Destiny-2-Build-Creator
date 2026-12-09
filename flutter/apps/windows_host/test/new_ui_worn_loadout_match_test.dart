import 'package:destiny2_windows_host/builds_mock/builds_mock_models.dart';
import 'package:destiny2_windows_host/new_ui/apply/worn_item_identity.dart';
import 'package:destiny2_windows_host/new_ui/apply/worn_loadout.dart';
import 'package:flutter_test/flutter_test.dart';

MockBuild _build({
  required String id,
  required String subclass,
  required List<MockSlotAssignment> slots,
  String exoticWeapon = 'Lumina',
  String? exoticWeaponSlot = 'primary',
  List<String> usesWeaponNames = const [],
  List<String> fragmentNames = const [],
  List<String> modNames = const [],
}) {
  return MockBuild(
    id: id,
    name: id,
    subclass: subclass,
    exoticArmor: slots.isEmpty ? '' : slots.first.pieceName,
    exoticWeapon: exoticWeapon,
    exoticWeaponSlot: exoticWeaponSlot,
    usesWeaponNames: usesWeaponNames,
    fragmentNames: fragmentNames,
    modNames: modNames,
    slots: slots,
    loop: 'loop',
    artifact: const MockArtifact(name: '—', season: ''),
    setBonuses: const [],
    stats: const [],
  );
}

WornLoadout _worn({
  Map<String, String> armor = const {},
  Map<String, String> weapons = const {},
  String subclass = 'Solar',
  List<String> fragments = const [],
  List<String> mods = const [],
}) {
  return WornLoadout(
    armor: {
      for (final e in armor.entries)
        e.key: WornItemIdentity.fromName(e.value),
    },
    weapons: {
      for (final e in weapons.entries)
        e.key: WornItemIdentity.fromName(e.value),
    },
    subclass: WornItemIdentity.fromName(subclass),
    fragments: [for (final f in fragments) WornItemIdentity.fromName(f)],
    mods: [for (final m in mods) WornItemIdentity.fromName(m)],
  );
}

void main() {
  final baseSlots = [
    const MockSlotAssignment(
      slot: 'helmet',
      setId: 'exotic',
      pieceName: 'Boots of the Assembler',
      isExoticSlot: true,
    ),
    const MockSlotAssignment(
      slot: 'arms',
      setId: 'set_a',
      pieceName: 'Aion Gauntlets',
    ),
    const MockSlotAssignment(
      slot: 'chest',
      setId: 'set_a',
      pieceName: 'Aion Chest',
    ),
    const MockSlotAssignment(
      slot: 'legs',
      setId: 'set_a',
      pieceName: 'Aion Legs',
    ),
    const MockSlotAssignment(
      slot: 'class_item',
      setId: 'set_a',
      pieceName: 'Aion Bond',
    ),
  ];

  test('mods alone still count as the same build (no prompt)', () {
    final saved = _build(
      id: 'b1',
      subclass: 'Solar',
      slots: baseSlots,
      fragmentNames: const ['Ember of Ashes'],
      modNames: const ['Powerful Friends'],
    );
    final worn = _worn(
      armor: {
        'helmet': 'Boots of the Assembler',
        'arms': 'Aion Gauntlets',
        'chest': 'Aion Chest',
        'legs': 'Aion Legs',
        'class_item': 'Aion Bond',
      },
      weapons: {'kinetic': 'Lumina'},
      subclass: 'Solar',
      fragments: const ['Ember of Ashes'],
      mods: const [' altogether Different Mod'],
    );
    expect(worn.matchesSameBuild(wornLoadoutFromMockBuild(saved)), isTrue);
    expect(
      findMatchingSavedBuild(worn: worn, savedBuilds: [saved])?.id,
      'b1',
    );
  });

  test('armor difference is not the same build (prompt)', () {
    final saved = _build(
      id: 'b1',
      subclass: 'Solar',
      slots: baseSlots,
    );
    final worn = _worn(
      armor: {
        'helmet': 'Dawn Chorus',
        'arms': 'Aion Gauntlets',
        'chest': 'Aion Chest',
        'legs': 'Aion Legs',
        'class_item': 'Aion Bond',
      },
      weapons: {'kinetic': 'Lumina'},
      subclass: 'Solar',
    );
    expect(worn.matchesSameBuild(wornLoadoutFromMockBuild(saved)), isFalse);
    expect(findMatchingSavedBuild(worn: worn, savedBuilds: [saved]), isNull);
  });

  test('weapon difference is not the same build', () {
    final saved = _build(
      id: 'b1',
      subclass: 'Solar',
      slots: baseSlots,
      exoticWeapon: 'Lumina',
    );
    final worn = _worn(
      armor: {
        'helmet': 'Boots of the Assembler',
        'arms': 'Aion Gauntlets',
        'chest': 'Aion Chest',
        'legs': 'Aion Legs',
        'class_item': 'Aion Bond',
      },
      weapons: {'kinetic': 'Sunshot'},
      subclass: 'Solar',
    );
    expect(worn.matchesSameBuild(wornLoadoutFromMockBuild(saved)), isFalse);
  });

  test('subclass difference is not the same build', () {
    final saved = _build(
      id: 'b1',
      subclass: 'Solar',
      slots: baseSlots,
    );
    final worn = _worn(
      armor: {
        'helmet': 'Boots of the Assembler',
        'arms': 'Aion Gauntlets',
        'chest': 'Aion Chest',
        'legs': 'Aion Legs',
        'class_item': 'Aion Bond',
      },
      weapons: {'kinetic': 'Lumina'},
      subclass: 'Void',
    );
    expect(worn.matchesSameBuild(wornLoadoutFromMockBuild(saved)), isFalse);
  });

  test('fragment difference is not the same build', () {
    final saved = _build(
      id: 'b1',
      subclass: 'Solar',
      slots: baseSlots,
      fragmentNames: const ['Ember of Ashes'],
    );
    final worn = _worn(
      armor: {
        'helmet': 'Boots of the Assembler',
        'arms': 'Aion Gauntlets',
        'chest': 'Aion Chest',
        'legs': 'Aion Legs',
        'class_item': 'Aion Bond',
      },
      weapons: {'kinetic': 'Lumina'},
      subclass: 'Solar',
      fragments: const ['Ember of Benevolence'],
    );
    expect(worn.matchesSameBuild(wornLoadoutFromMockBuild(saved)), isFalse);
  });

  test('empty slots match only when both sides empty for that slot', () {
    final a = _worn(
      armor: {'helmet': 'Dawn Chorus'},
      weapons: {'kinetic': 'Ergo Sum'},
      subclass: 'Prismatic',
    );
    final b = _worn(
      armor: {'helmet': 'Dawn Chorus', 'arms': 'Aion Gauntlets'},
      weapons: {'kinetic': 'Ergo Sum'},
      subclass: 'Prismatic',
    );
    expect(a.matchesSameBuild(b), isFalse);
    expect(a.matchesSameBuild(a), isTrue);
  });

  test('item hash match does not require instance id', () {
    final left = WornLoadout(
      armor: {
        'helmet': const WornItemIdentity(itemHash: 42, name: 'Dawn Chorus'),
      },
      subclass: WornItemIdentity.fromName('Prismatic'),
    );
    final right = WornLoadout(
      armor: {
        'helmet': const WornItemIdentity(itemHash: 42, name: 'Other Name'),
      },
      subclass: WornItemIdentity.fromName('Prismatic'),
    );
    expect(left.matchesSameBuild(right), isTrue);
  });
}
