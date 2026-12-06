import 'package:destiny2_domain/destiny2_domain.dart';
import 'package:test/test.dart';

void main() {
  group('parseWeaponUsesFromNotes', () {
    test('parses Uses list and strips trait suffixes', () {
      final names = parseWeaponUsesFromNotes(
        'Does: x\nUses: Eunoia, Sullen Claw, Forced Memorializer, '
        'Ergo Sum (trait: Perfect Fifth)\nSet: ',
      );
      expect(names, [
        'Eunoia',
        'Sullen Claw',
        'Forced Memorializer',
        'Ergo Sum',
      ]);
      // Negative: must not keep the trait parenthetical as its own name.
      expect(names.any((n) => n.toLowerCase().contains('perfect')), isFalse);
    });

    test('blank / missing Uses → empty', () {
      expect(parseWeaponUsesFromNotes(null), isEmpty);
      expect(parseWeaponUsesFromNotes('Loop: only'), isEmpty);
    });
  });

  group('recommendWeaponsFromSpec', () {
    final corpus = [
      const WeaponPeerCorpusEntry(
        id: 'p1',
        exoticName: 'Swarmers',
        subclassKey: 'strand',
        name: 'Threadling Army',
        note: 'threadlings forever',
        usesWeaponNames: ['Funnelweb', 'Lethal Abundance', 'Edge Transit'],
      ),
      const WeaponPeerCorpusEntry(
        id: 'p2',
        exoticName: 'Swarmers',
        subclassKey: 'strand',
        name: 'More Threadlings',
        usesWeaponNames: ['Funnelweb', 'Riptide', 'Edge Transit'],
      ),
      const WeaponPeerCorpusEntry(
        id: 'p3',
        exoticName: 'Swarmers',
        subclassKey: 'solar',
        name: 'Wrong subclass threadlings',
        usesWeaponNames: ['Calus Mini-Tool', 'Deliverance', 'Two-Tailed Fox'],
      ),
    ];

    final inventory = [
      _w(
        slot: EquipmentSlot.primary,
        hash: 1,
        id: 'a',
        name: 'Funnelweb',
        damage: 'Void',
      ),
      _w(
        slot: EquipmentSlot.primary,
        hash: 2,
        id: 'b',
        name: 'Calus Mini-Tool',
        damage: 'Solar',
      ),
      _w(
        slot: EquipmentSlot.special,
        hash: 3,
        id: 'c',
        name: 'Lethal Abundance',
        damage: 'Strand',
      ),
      _w(
        slot: EquipmentSlot.special,
        hash: 4,
        id: 'd',
        name: 'Riptide',
        damage: 'Stasis',
      ),
      _w(
        slot: EquipmentSlot.heavy,
        hash: 5,
        id: 'e',
        name: 'Edge Transit',
        damage: 'Void',
      ),
      _w(
        slot: EquipmentSlot.heavy,
        hash: 6,
        id: 'f',
        name: 'Two-Tailed Fox',
        damage: 'Solar',
        exotic: true,
      ),
    ];

    test('peers + keyword prefer Funnelweb; hold-out excludes self', () {
      final on = recommendWeaponsFromSpec(
        exoticName: 'Swarmers',
        subclassKey: 'strand',
        keyword: 'threadling',
        emptySlots: EquipmentSlot.weaponSlots,
        inventory: inventory,
        corpus: corpus,
        excludeIds: {'p1'},
      );
      expect(on.rule, 'creatorPeers');
      final primary = on.bySlot
          .firstWhere((s) => s.slot == EquipmentSlot.primary)
          .picks;
      expect(primary, isNotEmpty);
      expect(primary.first.item.name, 'Funnelweb');
      expect(primary.first.reason.toLowerCase(), contains('creators'));
      // Negative: exotic heavy must not appear when nonExoticOnly.
      final heavyNames = [
        for (final p in on.bySlot
            .firstWhere((s) => s.slot == EquipmentSlot.heavy)
            .picks)
          p.item.name,
      ];
      expect(heavyNames.contains('Two-Tailed Fox'), isFalse);
    });

    test('OFF empty corpus falls back to element/verb or none', () {
      final off = recommendWeaponsFromSpec(
        exoticName: 'Swarmers',
        subclassKey: 'strand',
        keyword: 'threadling',
        emptySlots: const [EquipmentSlot.special],
        inventory: inventory,
        corpus: const [],
      );
      // Strand special Lethal Abundance matches element.
      expect(off.bySlot.single.picks.first.item.name, 'Lethal Abundance');
      expect(off.rule, 'elementOrVerb');
      // Negative: must not claim creatorPeers without corpus.
      expect(off.rule == 'creatorPeers', isFalse);
    });

    test('default-off style: empty corpus + no keyword match → none picks ok',
        () {
      final none = recommendWeaponsFromSpec(
        exoticName: 'Unknown',
        subclassKey: 'arc',
        keyword: 'zzz',
        emptySlots: const [EquipmentSlot.primary],
        inventory: inventory,
        corpus: const [],
      );
      expect(none.rule, 'none');
      expect(none.bySlot.single.picks, isEmpty);
    });
  });

  group('hold-out benchmark', () {
    test('ON beats empty-corpus OFF when peers share Uses names', () {
      final corpus = [
        const WeaponPeerCorpusEntry(
          id: 'a',
          exoticName: 'Swarmers',
          subclassKey: 'strand',
          name: 'Threadling One',
          usesWeaponNames: ['Funnelweb', 'Riptide'],
        ),
        const WeaponPeerCorpusEntry(
          id: 'b',
          exoticName: 'Swarmers',
          subclassKey: 'strand',
          name: 'Threadling Two',
          usesWeaponNames: ['Funnelweb', 'Riptide'],
        ),
      ];
      final inventory = [
        _w(
          slot: EquipmentSlot.primary,
          hash: 1,
          id: 'i1',
          name: 'Funnelweb',
          damage: 'Void',
        ),
        _w(
          slot: EquipmentSlot.special,
          hash: 2,
          id: 'i2',
          name: 'Riptide',
          damage: 'Stasis',
        ),
      ];
      final cmp = runWeaponRecommendHoldOut(
        corpus: corpus,
        inventory: inventory,
      );
      expect(cmp.scored, greaterThan(0));
      expect(cmp.onTop3HitRate, greaterThan(cmp.offTop3HitRate));
      // Negative: OFF must not equal ON when peers drive hits.
      expect(cmp.deltaTop3HitRate == 0, isFalse);
    });
  });
}

FillInInventoryItem _w({
  required EquipmentSlot slot,
  required int hash,
  required String id,
  required String name,
  required String damage,
  bool exotic = false,
}) {
  return FillInInventoryItem(
    instanceId: id,
    itemHash: hash,
    slot: slot,
    name: name,
    isExotic: exotic,
    damageType: damage,
    weaponType: 'Auto Rifle',
  );
}
