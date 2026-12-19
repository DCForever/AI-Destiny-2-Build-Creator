/// BUG-20261218-019 regression: Optimize stat totals use base armor only.
///
/// Daniel, Dec 19, 2026 2:25 PM ET: "CSV values are base plus tuning deltas".
/// So an Optimize piece counts as its DIM "(Base)" stats plus the tuning
/// deltas of the tuning mod socketed on that piece. The tuning mod shows up in
/// the CSV "Perks N" columns ("'+Weapons / -Health*"). The tuned columns
/// (Weapons, Health, ...) also include stat mods and masterwork, so they are
/// NOT the target.
///
/// Synthetic rows only; ids are fake 19-digit values.
library;

import 'package:destiny2_domain/destiny2_domain.dart';
import 'package:test/test.dart';

const _header =
    'Name,Hash,Id,Tag,Rarity,Tier,Type,Source,Equippable,Power,Energy Capacity,'
    'Archetype,Tertiary Stat,Tuning Stat,Masterwork Tier,Owner,Locked,Equipped,'
    'Holofoil,Year,Season,Event,Weapons,Health,Class,Grenade,Super,Melee,Total,'
    'Weapons (Base),Health (Base),Class (Base),Grenade (Base),Super (Base),'
    'Melee (Base),Total (Base),Seasonal Mod,Loadouts,Notes,Perks 0,Perks 1,'
    'Perks 2,Perks 3,Perks 4,Perks 5,Perks 6,Perks 7,Perks 8';

/// One armor row. [tuned] and [base] are Weapons,Health,Class,Grenade,Super,Melee.
String _row(
  String name,
  int hash,
  String id,
  String type, {
  required List<int> tuned,
  required List<int> base,
  String tuningStat = '',
  List<String> perks = const [],
}) {
  final perkCells = [
    for (var i = 0; i < 9; i++) i < perks.length ? '"${perks[i]}"' : '',
  ];
  final tunedTotal = tuned.fold<int>(0, (a, b) => a + b);
  final baseTotal = base.fold<int>(0, (a, b) => a + b);
  return '$name,$hash,"""$id""",,Legendary,5,$type,legendaryengram,Warlock,'
      '2000,11,,,$tuningStat,5,Vault,false,false,,,,,'
      '${tuned.join(',')},$tunedTotal,${base.join(',')},$baseTotal,,,,'
      '${perkCells.join(',')}';
}

Map<ArmorStatName, int> _optimizeCsv(List<String> rows) {
  final parsed = parseDimArmorCsv([_header, ...rows].join('\n'));
  expect(parsed.isOk, isTrue, reason: parsed.error);
  final items = parsed.items!;
  expect(items, hasLength(5));
  final candidates = candidatesFromDimArmorItems(
    items: items,
    guardianClass: GuardianClass.warlock,
  );
  final response = optimizeArmorCore(ArmorOptimizeRequest(
    candidates: candidates,
    maxResults: 50,
  ));
  expect(response.combinations, hasLength(1));
  return response.combinations.single.estimatedStats;
}

const _slots = <(String, String)>[
  ('Techsec Helmet', 'Helmet'),
  ('Techsec Gauntlets', 'Gauntlets'),
  ('Techsec Chest', 'Chest Armor'),
  ('Techsec Legs', 'Leg Armor'),
  ('Techsec Bond', 'Warlock Bond'),
];

void main() {
  test('Optimize piece stats are CSV base plus the socketed tuning deltas', () {
    // Base:  Weapons 25, Health 20, Class 15, Grenade 10, Super 6, Melee 6.
    // Tuned: Weapons 32, Health 22, Class 18, Grenade 10, Super 8, Melee 6.
    // Tuned - base = +7, +2, +3, 0, +2, 0: stat mods / masterwork plus the
    // directional tuning "'+Weapons / -Health*" (+5 Weapons, -5 Health).
    // Expected per piece = base + tuning: Weapons 30, Health 15, Class 15,
    // Grenade 10, Super 6, Melee 6.
    final rows = <String>[
      for (var i = 0; i < _slots.length; i++)
        _row(
          _slots[i].$1,
          111001 + i,
          '200000000000000000${i + 1}',
          _slots[i].$2,
          tuned: const [32, 22, 18, 10, 8, 6],
          base: const [25, 20, 15, 10, 6, 6],
          tuningStat: 'Weapons',
          perks: const ["'Super Mod*", "'+Weapons / -Health*"],
        ),
    ];
    final stats = _optimizeCsv(rows);
    expect(
      stats[ArmorStatName.weapons],
      5 * 30,
      reason:
          'BUG-019: Weapons should be base 25 plus the +5 tuning delta = 30 per piece',
    );
    expect(
      stats[ArmorStatName.health],
      5 * 15,
      reason:
          'BUG-019: Health should be base 20 plus the -5 tuning delta = 15 per piece, not the tuned column 22',
    );
    expect(
      stats[ArmorStatName.classStat],
      5 * 15,
      reason:
          'BUG-019: Class has no tuning delta, so it stays at base 15, not the tuned column 18',
    );
  });

  test('Optimize piece stats stay at CSV base when no tuning mod is socketed',
      () {
    // Tuned Weapons 30 / Health 25, base Weapons 25 / Health 20, no tuning
    // perk in Perks.
    final rows = <String>[
      for (var i = 0; i < _slots.length; i++)
        _row(
          _slots[i].$1,
          111001 + i,
          '200000000000000000${i + 1}',
          _slots[i].$2,
          tuned: const [30, 25, 20, 10, 8, 6],
          base: const [25, 20, 15, 10, 6, 6],
        ),
    ];
    final stats = _optimizeCsv(rows);
    expect(
      stats[ArmorStatName.weapons],
      5 * 25,
      reason:
          'BUG-019: with no tuning mod, Weapons stays at base 25; the tuned column (mods/masterwork) does not count',
    );
    expect(stats[ArmorStatName.health], 5 * 20,
        reason: 'BUG-019: with no tuning mod, Health stays at base 20');
  });
}
