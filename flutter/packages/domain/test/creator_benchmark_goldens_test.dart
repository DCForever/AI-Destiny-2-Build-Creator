/// Hand-verified literal goldens for the synthetic graded benchmark (DBD-35).
///
/// Once a kit is verified best for params from the synthetic pool, its instance
/// ids / objective / graded score are pinned as literals (Daniel oracle rule).
library;

import 'package:destiny2_domain/destiny2_domain.dart';
import 'package:test/test.dart';

class _Golden {
  const _Golden({
    required this.dimId,
    required this.name,
    required this.priorities,
    required this.exoticHash,
    required this.exoticSlot,
    required this.setKey,
    required this.minPieces,
    required this.legendary,
    required this.oracleBestIds,
    required this.priorityBreakdown,
    required this.objective,
  });

  final String dimId;
  final String name;
  final List<ArmorStatName> priorities;
  final int exoticHash;
  final EquipmentSlot exoticSlot;
  final String setKey;
  final int minPieces;
  final List<CreatorLegendaryPiece> legendary;
  final List<String> oracleBestIds;
  final Map<ArmorStatName, int> priorityBreakdown;
  final int objective;
}

const _goldens = <_Golden>[
  _Golden(
    dimId: '26rg4fq',
    name: 'best easy pvp warlock',
    priorities: [ArmorStatName.health, ArmorStatName.melee],
    exoticHash: 3259193988,
    exoticSlot: EquipmentSlot.arms,
    setKey: 'Lustrous',
    minPieces: 2,
    legendary: [
      CreatorLegendaryPiece(
        hash: 1,
        slot: EquipmentSlot.helmet,
        setBonusKey: 'Lustrous',
      ),
      CreatorLegendaryPiece(
        hash: 2,
        slot: EquipmentSlot.chest,
        setBonusKey: 'Lustrous',
      ),
    ],
    oracleBestIds: [
      'ex-best-3259193988',
      'fill-best-class_item',
      'fill-best-legs',
      'set-best-Lustrous-chest',
      'set-best-Lustrous-helmet',
    ],
    // Health 52×5=260; Melee 13×5=65; objective 260+65=325.
    priorityBreakdown: {
      ArmorStatName.health: 260,
      ArmorStatName.melee: 65,
    },
    objective: 325,
  ),
  _Golden(
    dimId: '2dyewnq',
    name: 'Equipped',
    priorities: [ArmorStatName.melee],
    exoticHash: 2273643087,
    exoticSlot: EquipmentSlot.classItem,
    setKey: 'Techsec',
    minPieces: 2,
    legendary: [
      CreatorLegendaryPiece(
        hash: 1,
        slot: EquipmentSlot.helmet,
        setBonusKey: 'Techsec',
      ),
      CreatorLegendaryPiece(
        hash: 2,
        slot: EquipmentSlot.chest,
        setBonusKey: 'Techsec',
      ),
    ],
    oracleBestIds: [
      'ex-best-2273643087',
      'fill-best-arms',
      'fill-best-legs',
      'set-best-Techsec-chest',
      'set-best-Techsec-helmet',
    ],
    // Melee 52×5=260; objective=260.
    priorityBreakdown: {
      ArmorStatName.melee: 260,
    },
    objective: 260,
  ),
  _Golden(
    dimId: '2hadnoi',
    name: 'Equipped',
    priorities: [
      ArmorStatName.melee,
      ArmorStatName.grenade,
      ArmorStatName.superStat,
    ],
    exoticHash: 2463947681,
    exoticSlot: EquipmentSlot.legs,
    setKey: 'Smoke Jumper Set',
    minPieces: 4,
    legendary: [
      CreatorLegendaryPiece(
        hash: 1,
        slot: EquipmentSlot.helmet,
        setBonusKey: 'Smoke Jumper Set',
      ),
      CreatorLegendaryPiece(
        hash: 2,
        slot: EquipmentSlot.arms,
        setBonusKey: 'Smoke Jumper Set',
      ),
      CreatorLegendaryPiece(
        hash: 3,
        slot: EquipmentSlot.chest,
        setBonusKey: 'Smoke Jumper Set',
      ),
      CreatorLegendaryPiece(
        hash: 4,
        slot: EquipmentSlot.classItem,
        setBonusKey: 'Smoke Jumper Set',
      ),
    ],
    oracleBestIds: [
      'ex-best-2463947681',
      'set-best-Smoke Jumper Set-arms',
      'set-best-Smoke Jumper Set-chest',
      'set-best-Smoke Jumper Set-class_item',
      'set-best-Smoke Jumper Set-helmet',
    ],
    // Melee 52×5=260; Grenade 13×5=65; Super 12×5=60; 260+65+60=385.
    priorityBreakdown: {
      ArmorStatName.melee: 260,
      ArmorStatName.grenade: 65,
      ArmorStatName.superStat: 60,
    },
    objective: 385,
  ),
  _Golden(
    dimId: '2yr7jci',
    name: 'Apoth Build',
    priorities: [ArmorStatName.weapons, ArmorStatName.superStat],
    exoticHash: 1096253259,
    exoticSlot: EquipmentSlot.helmet,
    setKey: 'Lustrous',
    minPieces: 4,
    legendary: [
      CreatorLegendaryPiece(
        hash: 1,
        slot: EquipmentSlot.arms,
        setBonusKey: 'Lustrous',
      ),
      CreatorLegendaryPiece(
        hash: 2,
        slot: EquipmentSlot.chest,
        setBonusKey: 'Lustrous',
      ),
      CreatorLegendaryPiece(
        hash: 3,
        slot: EquipmentSlot.legs,
        setBonusKey: 'Lustrous',
      ),
      CreatorLegendaryPiece(
        hash: 4,
        slot: EquipmentSlot.classItem,
        setBonusKey: 'Lustrous',
      ),
    ],
    oracleBestIds: [
      'ex-best-1096253259',
      'set-best-Lustrous-arms',
      'set-best-Lustrous-chest',
      'set-best-Lustrous-class_item',
      'set-best-Lustrous-legs',
    ],
    // Weapons 52×5=260; Super 13×5=65; 260+65=325.
    priorityBreakdown: {
      ArmorStatName.weapons: 260,
      ArmorStatName.superStat: 65,
    },
    objective: 325,
  ),
  _Golden(
    dimId: '33ab7oq',
    name: 'Dungeon',
    priorities: [ArmorStatName.grenade, ArmorStatName.melee],
    exoticHash: 728668916,
    exoticSlot: EquipmentSlot.helmet,
    setKey: 'Techsec',
    minPieces: 4,
    legendary: [
      CreatorLegendaryPiece(
        hash: 1,
        slot: EquipmentSlot.arms,
        setBonusKey: 'Techsec',
      ),
      CreatorLegendaryPiece(
        hash: 2,
        slot: EquipmentSlot.chest,
        setBonusKey: 'Techsec',
      ),
      CreatorLegendaryPiece(
        hash: 3,
        slot: EquipmentSlot.legs,
        setBonusKey: 'Techsec',
      ),
      CreatorLegendaryPiece(
        hash: 4,
        slot: EquipmentSlot.classItem,
        setBonusKey: 'Techsec',
      ),
    ],
    oracleBestIds: [
      'ex-best-728668916',
      'set-best-Techsec-arms',
      'set-best-Techsec-chest',
      'set-best-Techsec-class_item',
      'set-best-Techsec-legs',
    ],
    // Grenade 52×5=260; Melee 13×5=65; 260+65=325.
    priorityBreakdown: {
      ArmorStatName.grenade: 260,
      ArmorStatName.melee: 65,
    },
    objective: 325,
  ),
];

void main() {
  group('creator benchmark literal goldens', () {
    for (final g in _goldens) {
      test('golden ${g.dimId} ${g.name}', () {
        final target = CreatorBenchmarkTarget(
          dimId: g.dimId,
          name: g.name,
          season: 'S27',
          exoticArmorHash: g.exoticHash,
          exoticSlot: g.exoticSlot,
          setGoals: [
            SetBonusCoverageGoal(setBonusKey: g.setKey, minPieces: g.minPieces),
          ],
          legendarySetPieces: g.legendary,
          statPriorities: g.priorities,
          statModCounts: {
            for (final p in g.priorities) p: 1,
          },
        );
        final pool = syntheticPoolForCreatorTarget(target);
        final oracle = oracleRankKits(candidates: pool, target: target);
        expect(oracle, isA<List<ArmorCombination>>());
        expect(oracle, isNotEmpty);
        final best = oracle!.first;
        final ids = [for (final p in best.pieces) p.instanceId]..sort();
        expect(ids, g.oracleBestIds);

        for (final e in g.priorityBreakdown.entries) {
          expect(best.estimatedStats[e.key], e.value);
        }
        final obj = creatorBenchmarkObjective(
          best.estimatedStats,
          g.priorities,
        );
        final summed = g.priorityBreakdown.values.fold<int>(0, (a, b) => a + b);
        expect(summed, g.objective);
        expect(obj, g.objective);

        final response = optimizeArmorCore(
          ArmorOptimizeRequest(
            candidates: pool,
            constraints: KitConstraints(
              lockedExoticItemHash: g.exoticHash,
              setBonusGoals: target.setGoals,
            ),
            statPriorities: g.priorities,
            rankingMode: ArmorOptimizeRankingMode.standard,
            maxResults: 25,
          ),
        );
        final score = scoreCreatorBuildGraded(
          target: target,
          response: response,
          pool: pool,
          oracleRanked: oracle,
        );
        expect(score.gradedScore, 1.0);
        expect(score.top1EqualsOracle, isTrue);
        expect(score.oracleBestKey == 'not-the-kit', isFalse);
      });
    }
  });
}
