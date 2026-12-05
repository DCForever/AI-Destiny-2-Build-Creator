/// Brute-force oracle + literal goldens for armor optimizeArmorCore.
///
/// Each case:
/// 1) independent full enumeration (no prune) scored with public APIs
/// 2) hand-checked literal golden (instance IDs + stats) independent of scorer
/// 3) negative assert that a known-worse kit is not first
library;

import 'package:destiny2_domain/destiny2_domain.dart';
import 'package:test/test.dart';

import 'optimizer_oracle_helper.dart';

void main() {
  group('oracle: stat priorities', () {
    // Tiny pool: 2 helmets × 2 arms × 1 elsewhere = 4 kits.
    // Priorities: Weapons then Melee.
    //
    // Hand arithmetic (flats contribute +10 Weapons / +10 Melee each ×3):
    //   h-hiW+a-hiW+flats: W=40+40+30=110, M=5+5+30=40   ← winner
    //   h-hiM+a-hiW+flats: W=20+40+30=90,  M=30+5+30=65  ← runner-up
    //   h-hiW+a-hiM+flats: W=40+15+30=85,  M=5+30+30=65
    //   h-hiM+a-hiM+flats: W=20+15+30=65,  M=30+30+30=90
    final priorities = const [ArmorStatName.weapons, ArmorStatName.melee];
    final pool = _statPriorityPool();
    const goldenWinnerIds = ['h-hiW', 'a-hiW', 'c-flat', 'l-flat', 'ci-flat'];
    const goldenRunnerUpIds = ['h-hiM', 'a-hiW', 'c-flat', 'l-flat', 'ci-flat'];
    const goldenWorseIds = ['h-hiW', 'a-hiM', 'c-flat', 'l-flat', 'ci-flat'];
    const goldenTop3Keys = [
      'a-hiW|c-flat|ci-flat|h-hiW|l-flat',
      'a-hiW|c-flat|ci-flat|h-hiM|l-flat',
      'a-hiM|c-flat|ci-flat|h-hiW|l-flat',
    ];
    const goldenWinnerStats = {
      ArmorStatName.health: 40,
      ArmorStatName.melee: 40,
      ArmorStatName.grenade: 40,
      ArmorStatName.superStat: 40,
      ArmorStatName.classStat: 40,
      ArmorStatName.weapons: 110,
    };

    test('skeptic_stat_priorities_first_and_topN_match_oracle_and_golden', () {
      final request = ArmorOptimizeRequest(
        candidates: pool,
        statPriorities: priorities,
        preferReuse: false,
        maxResults: 10,
      );
      final actual = optimizeArmorCore(request);
      final oracle = oracleEnumerateAndRank(
        candidates: pool,
        priorities: priorities,
      );

      expect(actual.combinations.length, greaterThan(0));
      expect(oracle.length, greaterThan(0));
      expect(actual.combinations.length, oracle.length);

      // Literal golden — independent of shared scorer.
      expect(
        combinationInstanceIds(actual.combinations.first).toSet(),
        goldenWinnerIds.toSet(),
      );
      expect(statsOf(actual.combinations.first), goldenWinnerStats);
      expect(actual.combinations.first.score, 310);

      // Runtime oracle order (full top-N).
      expect(
        [
          for (final c in actual.combinations) kitInstanceKeyFromCombination(c),
        ],
        [
          for (final c in oracle) kitInstanceKeyFromCombination(c),
        ],
      );
      expect(
        [
          for (final c in actual.combinations.take(3))
            kitInstanceKeyFromCombination(c),
        ],
        goldenTop3Keys,
      );

      // Negative: known runner-up / worse kits are not first.
      final firstKey = kitInstanceKeyFromCombination(actual.combinations.first);
      expect(firstKey, isNot(kitInstanceKeyFromIds(goldenRunnerUpIds)));
      expect(firstKey, isNot(kitInstanceKeyFromIds(goldenWorseIds)));
      expect(
        combinationInstanceIds(actual.combinations.first).toSet(),
        isNot(goldenRunnerUpIds.toSet()),
      );
    });
  });

  group('oracle: set-bonus goals (table-driven filter + rank)', () {
    final pool = _setBonusMixedPool();

    final cases = <_SetBonusOracleCase>[
      _SetBonusOracleCase(
        name: '2pc_TechSec',
        goals: const [
          SetBonusCoverageGoal(setBonusKey: 'TechSec', minPieces: 2),
        ],
        // Filter: ≥2 non-exotic TechSec. Rank by Weapons — exotic helmet
        // (W50) may be worn but does not count toward the tier:
        //   h-ex+a-tech+c-high+l-tech+ci-two → TechSec=2, W=50+20+35+20+12=137
        //   runner-up swaps ci-two→ci-tech → W=135
        expectedAllowedContains: const [
          'a-tech|c-high|ci-two|h-ex|l-tech',
          'a-tech|c-high|ci-two|h-tech|l-two',
        ],
        expectedAllowedExcludes: const [
          // Exotic TechSec does not count; only zero legendary TechSec here.
          'a-other|c-high|ci-two|h-ex|l-two',
        ],
        goldenWinnerIds: const [
          'h-ex',
          'a-tech',
          'c-high',
          'l-tech',
          'ci-two',
        ],
        goldenWinnerWeapons: 137,
        goldenRunnerUpIds: const [
          'h-ex',
          'a-tech',
          'c-high',
          'l-tech',
          'ci-tech',
        ],
      ),
      _SetBonusOracleCase(
        name: '4pc_TechSec',
        goals: const [
          SetBonusCoverageGoal(setBonusKey: 'TechSec', minPieces: 4),
        ],
        // ≥4 non-exotic TechSec. Best W uses exotic helmet as the 5th slot:
        //   h-ex+a-tech+c-tech+l-tech+ci-tech → 4 TechSec, W=50+20+20+20+10=120
        //   runner-up all-legendary with c-high: W=20+20+35+20+10=105
        expectedAllowedContains: const [
          'a-tech|c-tech|ci-tech|h-ex|l-tech',
          'a-tech|c-tech|ci-two|h-tech|l-tech',
        ],
        expectedAllowedExcludes: const [
          'a-tech|c-high|ci-two|h-tech|l-two', // only 2 TechSec
        ],
        goldenWinnerIds: const [
          'h-ex',
          'a-tech',
          'c-tech',
          'l-tech',
          'ci-tech',
        ],
        goldenWinnerWeapons: 120,
        goldenRunnerUpIds: const [
          'h-tech',
          'a-tech',
          'c-high',
          'l-tech',
          'ci-tech',
        ],
      ),
      _SetBonusOracleCase(
        name: '2plus2_TechSec_Twofer',
        goals: const [
          SetBonusCoverageGoal(setBonusKey: 'TechSec', minPieces: 2),
          SetBonusCoverageGoal(setBonusKey: 'Twofer', minPieces: 2),
        ],
        // 2 TechSec + 2 Twofer. Best W:
        //   h-ex+a-tech+c-tech+l-two+ci-two → W=50+20+20+12+12=114
        //   runner-up h-tech+a-tech+c-high+l-two+ci-two → W=99
        expectedAllowedContains: const [
          'a-tech|c-tech|ci-two|h-ex|l-two',
          'a-tech|c-high|ci-two|h-tech|l-two',
        ],
        expectedAllowedExcludes: const [
          'a-tech|c-tech|ci-tech|h-tech|l-tech', // 5 TechSec, 0 Twofer
        ],
        goldenWinnerIds: const [
          'h-ex',
          'a-tech',
          'c-tech',
          'l-two',
          'ci-two',
        ],
        goldenWinnerWeapons: 114,
        goldenRunnerUpIds: const [
          'h-tech',
          'a-tech',
          'c-high',
          'l-two',
          'ci-two',
        ],
      ),
      _SetBonusOracleCase(
        name: 'exotic_does_not_count_toward_2pc',
        goals: const [
          SetBonusCoverageGoal(setBonusKey: 'TechSec', minPieces: 2),
        ],
        // h-ex carries TechSec key but is exotic → does not contribute.
        // Kits that rely on h-ex + one legendary TechSec are rejected.
        expectedAllowedContains: const [
          'a-tech|c-high|ci-two|h-ex|l-tech', // exotic + 2 legendary TechSec
        ],
        expectedAllowedExcludes: const [
          'a-tech|c-high|ci-two|h-ex|l-two', // exotic + 1 TechSec only
          'a-other|c-high|ci-two|h-ex|l-two', // exotic + 0 TechSec
        ],
        goldenWinnerIds: const [
          'h-ex',
          'a-tech',
          'c-high',
          'l-tech',
          'ci-two',
        ],
        goldenWinnerWeapons: 137,
        goldenRunnerUpIds: const [
          'h-ex',
          'a-tech',
          'c-high',
          'l-tech',
          'ci-tech',
        ],
      ),
      _SetBonusOracleCase(
        name: 'unsatisfiable_4pc',
        goals: const [
          SetBonusCoverageGoal(setBonusKey: 'NoSuchSet', minPieces: 4),
        ],
        expectedAllowedContains: const [],
        expectedAllowedExcludes: const [],
        expectEmpty: true,
        emptyCode: ArmorOptimizeEmptyReasonCode.setBonusUnsatisfiable,
        goldenWinnerIds: const [],
        goldenWinnerWeapons: 0,
        goldenRunnerUpIds: const [],
      ),
    ];

    for (final c in cases) {
      test('skeptic_set_bonus_filter_${c.name}', () {
        final constraints = KitConstraints(setBonusGoals: c.goals);
        final allowed = oracleAllowedKitKeys(
          candidates: pool,
          constraints: constraints,
        );
        final actual = optimizeArmorCore(
          ArmorOptimizeRequest(
            candidates: pool,
            constraints: constraints,
            statPriorities: const [ArmorStatName.weapons],
            maxResults: 50,
          ),
        );
        final actualKeys = {
          for (final combo in actual.combinations)
            kitInstanceKeyFromCombination(combo),
        };

        if (c.expectEmpty) {
          expect(allowed, isEmpty);
          expect(actual.combinations, hasLength(0));
          expect(
            actual.emptyReason?.code,
            ArmorOptimizeEmptyReasonCode.setBonusUnsatisfiable,
          );
          return;
        }

        // Filter contract: optimizer results ⊆ oracle-allowed, and every
        // returned kit meets the goal; exact allowed set matches oracle.
        expect(actualKeys.every(allowed.contains), isTrue);
        expect(actualKeys, unorderedEquals(allowed));
        for (final key in c.expectedAllowedContains) {
          expect(allowed, contains(key));
        }
        for (final key in c.expectedAllowedExcludes) {
          expect(allowed, isNot(contains(key)));
        }
        for (final combo in actual.combinations) {
          expect(
            satisfiesSetBonusGoals(
              [
                for (final p in combo.pieces)
                  oraclePiece(
                    slot: p.slot,
                    itemHash: p.itemHash,
                    instanceId: p.instanceId,
                    isExotic: p.isExotic,
                    setBonusKey: p.setBonusKey,
                    stats: p.statValues,
                  ),
              ],
              c.goals,
            ),
            isTrue,
          );
        }
      });

      test('skeptic_set_bonus_rank_${c.name}', () {
        if (c.expectEmpty) {
          final actual = optimizeArmorCore(
            ArmorOptimizeRequest(
              candidates: pool,
              constraints: KitConstraints(setBonusGoals: c.goals),
              maxResults: 50,
            ),
          );
          expect(actual.combinations, isEmpty);
          expect(actual.emptyReason?.code, c.emptyCode);
          return;
        }

        final constraints = KitConstraints(setBonusGoals: c.goals);
        final priorities = const [ArmorStatName.weapons];
        final actual = optimizeArmorCore(
          ArmorOptimizeRequest(
            candidates: pool,
            constraints: constraints,
            statPriorities: priorities,
            maxResults: 50,
          ),
        );
        final oracle = oracleEnumerateAndRank(
          candidates: pool,
          constraints: constraints,
          priorities: priorities,
        );

        expect(actual.combinations, isNotEmpty);
        expect(
          [
            for (final combo in actual.combinations)
              kitInstanceKeyFromCombination(combo),
          ],
          [
            for (final combo in oracle) kitInstanceKeyFromCombination(combo),
          ],
        );

        // Literal golden winner.
        expect(
          combinationInstanceIds(actual.combinations.first).toSet(),
          c.goldenWinnerIds.toSet(),
        );
        expect(
          actual.combinations.first.estimatedStats[ArmorStatName.weapons],
          c.goldenWinnerWeapons,
        );

        // Negative: runner-up is not first.
        expect(
          combinationInstanceIds(actual.combinations.first).toSet(),
          isNot(c.goldenRunnerUpIds.toSet()),
        );
      });
    }
  });

  group('oracle: locked exotic filter then rank', () {
    // Pool: locked exotic helmet hash 9001 plus a legendary helmet; 2 arms.
    // Filter: every allowed kit contains h-ex (itemHash 9001).
    // Rank priorities Weapons:
    //   h-ex(W10)+a-hi(W40)+flats(30) = W80  ← winner (exotic locked, low W)
    //   h-ex(W10)+a-lo(W20)+flats(30) = W60  ← runner-up
    // Legendary helmet kits are excluded by the lock even when W is higher.
    final pool = _lockedExoticPool();
    const lockedHash = 9001;
    final constraints = const KitConstraints(lockedExoticItemHash: lockedHash);
    const priorities = [ArmorStatName.weapons];
    const goldenWinnerIds = ['h-ex', 'a-hi', 'c-flat', 'l-flat', 'ci-flat'];
    const goldenRunnerUpIds = ['h-ex', 'a-lo', 'c-flat', 'l-flat', 'ci-flat'];
    const excludedHighWeaponsLegendary = [
      'h-leg',
      'a-hi',
      'c-flat',
      'l-flat',
      'ci-flat',
    ];

    test('skeptic_locked_exotic_filter_exact_allowed_kits', () {
      final allowed = oracleAllowedKitKeys(
        candidates: pool,
        constraints: constraints,
      );
      final actual = optimizeArmorCore(
        ArmorOptimizeRequest(
          candidates: pool,
          constraints: constraints,
          statPriorities: priorities,
          maxResults: 50,
        ),
      );
      final actualKeys = {
        for (final c in actual.combinations) kitInstanceKeyFromCombination(c),
      };

      expect(
        allowed,
        {
          kitInstanceKeyFromIds(goldenWinnerIds),
          kitInstanceKeyFromIds(goldenRunnerUpIds),
        },
      );
      expect(actualKeys, equals(allowed));
      expect(
        allowed,
        isNot(contains(kitInstanceKeyFromIds(excludedHighWeaponsLegendary))),
      );
      for (final combo in actual.combinations) {
        expect(combo.pieces.any((p) => p.itemHash == lockedHash), isTrue);
      }
    });

    test('skeptic_locked_exotic_rank_matches_oracle_and_golden', () {
      final actual = optimizeArmorCore(
        ArmorOptimizeRequest(
          candidates: pool,
          constraints: constraints,
          statPriorities: priorities,
          maxResults: 50,
        ),
      );
      final oracle = oracleEnumerateAndRank(
        candidates: pool,
        constraints: constraints,
        priorities: priorities,
      );

      expect(
        [
          for (final c in actual.combinations) kitInstanceKeyFromCombination(c),
        ],
        [
          for (final c in oracle) kitInstanceKeyFromCombination(c),
        ],
      );
      expect(
        combinationInstanceIds(actual.combinations.first).toSet(),
        goldenWinnerIds.toSet(),
      );
      expect(
        actual.combinations.first.estimatedStats[ArmorStatName.weapons],
        80,
      );
      // Negative: runner-up / excluded legendary kit is not first.
      expect(
        combinationInstanceIds(actual.combinations.first).toSet(),
        isNot(goldenRunnerUpIds.toSet()),
      );
      expect(
        combinationInstanceIds(actual.combinations.first).toSet(),
        isNot(excludedHighWeaponsLegendary.toSet()),
      );
    });
  });
}

class _SetBonusOracleCase {
  const _SetBonusOracleCase({
    required this.name,
    required this.goals,
    required this.expectedAllowedContains,
    required this.expectedAllowedExcludes,
    required this.goldenWinnerIds,
    required this.goldenWinnerWeapons,
    required this.goldenRunnerUpIds,
    this.expectEmpty = false,
    this.emptyCode,
  });

  final String name;
  final List<SetBonusCoverageGoal> goals;
  final List<String> expectedAllowedContains;
  final List<String> expectedAllowedExcludes;
  final List<String> goldenWinnerIds;
  final int goldenWinnerWeapons;
  final List<String> goldenRunnerUpIds;
  final bool expectEmpty;
  final ArmorOptimizeEmptyReasonCode? emptyCode;
}

List<CandidatePiece> _statPriorityPool() {
  Map<ArmorStatName, int> s({int w = 0, int m = 0, int other = 5}) => {
        ArmorStatName.health: other,
        ArmorStatName.melee: m,
        ArmorStatName.grenade: other,
        ArmorStatName.superStat: other,
        ArmorStatName.classStat: other,
        ArmorStatName.weapons: w,
      };
  Map<ArmorStatName, int> flat() => s(w: 10, m: 10, other: 10);

  return [
    oraclePiece(
      slot: EquipmentSlot.helmet,
      itemHash: 1,
      instanceId: 'h-hiW',
      stats: s(w: 40, m: 5, other: 5),
    ),
    oraclePiece(
      slot: EquipmentSlot.helmet,
      itemHash: 2,
      instanceId: 'h-hiM',
      stats: s(w: 20, m: 30, other: 5),
    ),
    oraclePiece(
      slot: EquipmentSlot.arms,
      itemHash: 3,
      instanceId: 'a-hiW',
      stats: s(w: 40, m: 5, other: 5),
    ),
    oraclePiece(
      slot: EquipmentSlot.arms,
      itemHash: 4,
      instanceId: 'a-hiM',
      stats: s(w: 15, m: 30, other: 5),
    ),
    oraclePiece(
      slot: EquipmentSlot.chest,
      itemHash: 5,
      instanceId: 'c-flat',
      stats: flat(),
    ),
    oraclePiece(
      slot: EquipmentSlot.legs,
      itemHash: 6,
      instanceId: 'l-flat',
      stats: flat(),
    ),
    oraclePiece(
      slot: EquipmentSlot.classItem,
      itemHash: 7,
      instanceId: 'ci-flat',
      stats: flat(),
    ),
  ];
}

List<CandidatePiece> _setBonusMixedPool() {
  Map<ArmorStatName, int> s(int weapons, {int other = 8}) => {
        ArmorStatName.health: other,
        ArmorStatName.melee: other,
        ArmorStatName.grenade: other,
        ArmorStatName.superStat: other,
        ArmorStatName.classStat: other,
        ArmorStatName.weapons: weapons,
      };

  return [
    oraclePiece(
      slot: EquipmentSlot.helmet,
      itemHash: 101,
      instanceId: 'h-tech',
      setBonusKey: 'TechSec',
      stats: s(20),
    ),
    oraclePiece(
      slot: EquipmentSlot.helmet,
      itemHash: 9001,
      instanceId: 'h-ex',
      isExotic: true,
      setBonusKey: 'TechSec',
      stats: s(50),
    ),
    oraclePiece(
      slot: EquipmentSlot.arms,
      itemHash: 102,
      instanceId: 'a-tech',
      setBonusKey: 'TechSec',
      stats: s(20),
    ),
    oraclePiece(
      slot: EquipmentSlot.arms,
      itemHash: 202,
      instanceId: 'a-other',
      setBonusKey: 'Other',
      stats: s(18),
    ),
    oraclePiece(
      slot: EquipmentSlot.chest,
      itemHash: 103,
      instanceId: 'c-tech',
      setBonusKey: 'TechSec',
      stats: s(20),
    ),
    oraclePiece(
      slot: EquipmentSlot.chest,
      itemHash: 303,
      instanceId: 'c-high',
      setBonusKey: 'Other',
      stats: s(35),
    ),
    oraclePiece(
      slot: EquipmentSlot.legs,
      itemHash: 104,
      instanceId: 'l-tech',
      setBonusKey: 'TechSec',
      stats: s(20),
    ),
    oraclePiece(
      slot: EquipmentSlot.legs,
      itemHash: 204,
      instanceId: 'l-two',
      setBonusKey: 'Twofer',
      stats: s(12),
    ),
    oraclePiece(
      slot: EquipmentSlot.classItem,
      itemHash: 105,
      instanceId: 'ci-tech',
      setBonusKey: 'TechSec',
      stats: s(10),
    ),
    oraclePiece(
      slot: EquipmentSlot.classItem,
      itemHash: 205,
      instanceId: 'ci-two',
      setBonusKey: 'Twofer',
      stats: s(12),
    ),
  ];
}

List<CandidatePiece> _lockedExoticPool() {
  Map<ArmorStatName, int> s({required int w, int other = 10}) => {
        ArmorStatName.health: other,
        ArmorStatName.melee: other,
        ArmorStatName.grenade: other,
        ArmorStatName.superStat: other,
        ArmorStatName.classStat: other,
        ArmorStatName.weapons: w,
      };

  return [
    oraclePiece(
      slot: EquipmentSlot.helmet,
      itemHash: 9001,
      instanceId: 'h-ex',
      isExotic: true,
      stats: s(w: 10),
    ),
    oraclePiece(
      slot: EquipmentSlot.helmet,
      itemHash: 8001,
      instanceId: 'h-leg',
      stats: s(w: 50),
    ),
    oraclePiece(
      slot: EquipmentSlot.arms,
      itemHash: 2,
      instanceId: 'a-hi',
      stats: s(w: 40),
    ),
    oraclePiece(
      slot: EquipmentSlot.arms,
      itemHash: 3,
      instanceId: 'a-lo',
      stats: s(w: 20),
    ),
    oraclePiece(
      slot: EquipmentSlot.chest,
      itemHash: 4,
      instanceId: 'c-flat',
      stats: s(w: 10),
    ),
    oraclePiece(
      slot: EquipmentSlot.legs,
      itemHash: 5,
      instanceId: 'l-flat',
      stats: s(w: 10),
    ),
    oraclePiece(
      slot: EquipmentSlot.classItem,
      itemHash: 6,
      instanceId: 'ci-flat',
      stats: s(w: 10),
    ),
  ];
}
