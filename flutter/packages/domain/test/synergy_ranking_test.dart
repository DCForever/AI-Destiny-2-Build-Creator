/// Synergy ranking toggle tests (DBD-42 / PR C).
library;

import 'dart:convert';
import 'dart:io';

import 'package:destiny2_domain/destiny2_domain.dart';
import 'package:test/test.dart';

void main() {
  late SynergyCoverageLoadResult bundledCoverage;

  setUpAll(() {
    final csvText = File(
      _repoPath('flutter/apps/windows_host/assets/synergy/coverage-table.csv'),
    ).readAsStringSync();
    bundledCoverage = parseSynergyCoverageTable(csvText);
  });

  group('default off', () {
    test('ArmorOptimizeRequest and WeaponOptimizeRequest default standard', () {
      const armor = ArmorOptimizeRequest(candidates: []);
      expect(armor.rankingMode, ArmorOptimizeRankingMode.standard);
      expect(armor.synergyTagWeights, isEmpty);

      const weapons = WeaponOptimizeRequest(
        emptySlots: [],
        inventory: [],
        subclassKey: 'solar',
      );
      expect(weapons.rankingMode, WeaponOptimizeRankingMode.standard);
      expect(weapons.synergyTagWeights, isEmpty);
      // Negative: default must not be synergy.
      expect(armor.rankingMode == ArmorOptimizeRankingMode.synergy, isFalse);
      expect(weapons.rankingMode == WeaponOptimizeRankingMode.synergy, isFalse);
    });
  });

  group('toggle-off equality (armor + weapons)', () {
    test('three builds including Boots Assembler match stat-only order', () {
      expect(bundledCoverage.isOk, isTrue, reason: bundledCoverage.detail);

      final builds = <({String id, List<CandidatePiece> pool, KitConstraints c})>[
        (
          id: 'boots',
          pool: _armorPoolFor(
            exoticHash: 12345,
            exoticName: 'Boots of the Assembler',
            setKey: 'Seventh Seraph',
          ),
          c: const KitConstraints(
            lockedExoticItemHash: 12345,
            setBonusGoals: [
              SetBonusCoverageGoal(setBonusKey: 'Seventh Seraph', minPieces: 2),
            ],
          ),
        ),
        (
          id: 'geomag',
          pool: _armorPoolFor(
            exoticHash: 22222,
            exoticName: 'Geomag Stabilizers',
            setKey: 'TechSec',
          ),
          c: const KitConstraints(
            lockedExoticItemHash: 22222,
            setBonusGoals: [
              SetBonusCoverageGoal(setBonusKey: 'TechSec', minPieces: 2),
            ],
          ),
        ),
        (
          id: 'osmiomancy',
          pool: _armorPoolFor(
            exoticHash: 33333,
            exoticName: 'Osmiomancy Gloves',
            setKey: 'AION Adapter',
          ),
          c: const KitConstraints(
            lockedExoticItemHash: 33333,
            setBonusGoals: [
              SetBonusCoverageGoal(setBonusKey: 'AION Adapter', minPieces: 2),
            ],
          ),
        ),
      ];

      // Literal pre-PR OFF order (DBD-35 / 442531e pools) — freeze against
      // future ranking drift when the toggle is OFF.
      const frozenOffArmorKeys = <String>[
        'helmet:h1|arms:a1|chest:c1|legs:l1|class_item:ci1',
        'helmet:h1|arms:a2|chest:c1|legs:l1|class_item:ci1',
        'helmet:h2|arms:a1|chest:c1|legs:l1|class_item:ci1',
        'helmet:h2|arms:a2|chest:c1|legs:l1|class_item:ci1',
      ];

      for (final b in builds) {
        final off = optimizeArmorCore(
          ArmorOptimizeRequest(
            candidates: b.pool,
            constraints: b.c,
            statPriorities: const [
              ArmorStatName.grenade,
              ArmorStatName.superStat,
            ],
            rankingMode: ArmorOptimizeRankingMode.standard,
            maxResults: 10,
          ),
        );
        final onWithoutContext = optimizeArmorCore(
          ArmorOptimizeRequest(
            candidates: b.pool,
            constraints: b.c,
            statPriorities: const [
              ArmorStatName.grenade,
              ArmorStatName.superStat,
            ],
            rankingMode: ArmorOptimizeRankingMode.synergy,
            maxResults: 10,
          ),
        );
        expect(off.combinations, isNotEmpty, reason: b.id);
        expect(
          _armorOrderKeys(off),
          equals(frozenOffArmorKeys),
          reason: '${b.id} frozen OFF armor order',
        );
        expect(
          _armorOrderKeys(onWithoutContext),
          equals(_armorOrderKeys(off)),
          reason: '${b.id} toggle-off equality',
        );
      }

      // Boots Assembler fixture profile builds without crashing.
      final matrixText = File(
        'test/fixtures/synergy/boots_assembler_solar_matrix.json',
      ).readAsStringSync();
      final rows = parseWarlockMatrix(jsonDecode(matrixText));
      expect(rows, hasLength(1));
      expect(rows.single.exoticName, 'Boots of the Assembler');
      final profile = buildSynergyProfile(
        input: BuildSynergyProfileInput.fromWarlockMatrix(rows.single),
        coverage: bundledCoverage,
        buildLoops: BuildLoopsLoadResult.unavailable('lazy off'),
      );
      // Unavailable loops → empty profile (fail-closed), still no crash.
      expect(profile.isEmpty, isTrue);

      final weapons = _weaponInventory();
      final wOff = optimizeWeapons(
        WeaponOptimizeRequest(
          emptySlots: const [
            EquipmentSlot.primary,
            EquipmentSlot.special,
            EquipmentSlot.heavy,
          ],
          inventory: weapons,
          subclassKey: 'solar',
          rankingMode: WeaponOptimizeRankingMode.standard,
          maxResults: 3,
        ),
      );
      final wOnEmpty = optimizeWeapons(
        WeaponOptimizeRequest(
          emptySlots: const [
            EquipmentSlot.primary,
            EquipmentSlot.special,
            EquipmentSlot.heavy,
          ],
          inventory: weapons,
          subclassKey: 'solar',
          rankingMode: WeaponOptimizeRankingMode.synergy,
          maxResults: 3,
        ),
      );
      expect(wOff.combinations, isNotEmpty);
      const frozenOffWeaponKeys = <String>[
        'primary:wp1|special:ws1|heavy:wh1',
        'primary:wp2|special:ws2|heavy:wh2',
      ];
      expect(
        _weaponOrderKeys(wOff),
        equals(frozenOffWeaponKeys),
        reason: 'frozen OFF weapon order',
      );
      expect(_weaponOrderKeys(wOnEmpty), equals(_weaponOrderKeys(wOff)));
    });
  });

  group('inferred_loop ranking', () {
    test('inferred-only match never outranks equal matrix/quoted tag', () {
      final matrixBonus = synergyBonusForTags(
        tagWeights: const {'scorch': 10},
        candidateTags: const ['Scorch'],
      );
      final inferredBonus = synergyBonusForTags(
        tagWeights: const {'scorch': 2},
        candidateTags: const ['Scorch'],
      );
      expect(
        inferredBonus,
        lessThan(matrixBonus),
      );
      expect(
        inferredBonus,
        equals(kSynergyOriginWeights[SynergyTagOrigin.inferredLoop]),
      );
      expect(
        matrixBonus,
        equals(kSynergyOriginWeights[SynergyTagOrigin.matrixLoop]),
      );

      final pool = _armorPoolFor(
        exoticHash: 101,
        exoticName: 'X',
        setKey: 'TechSec',
      );
      final off = optimizeArmorCore(
        ArmorOptimizeRequest(
          candidates: pool,
          constraints: const KitConstraints(
            lockedExoticItemHash: 101,
            setBonusGoals: [
              SetBonusCoverageGoal(setBonusKey: 'TechSec', minPieces: 2),
            ],
          ),
          rankingMode: ArmorOptimizeRankingMode.standard,
          synergyTagWeights: const {'scorch': 2},
          synergyItemTagsByHash: const {
            201: ['Scorch'],
            202: ['Scorch'],
          },
          maxResults: 5,
        ),
      );
      final offPlain = optimizeArmorCore(
        ArmorOptimizeRequest(
          candidates: pool,
          constraints: const KitConstraints(
            lockedExoticItemHash: 101,
            setBonusGoals: [
              SetBonusCoverageGoal(setBonusKey: 'TechSec', minPieces: 2),
            ],
          ),
          rankingMode: ArmorOptimizeRankingMode.standard,
          maxResults: 5,
        ),
      );
      // Toggle OFF: inferred tags change nothing.
      expect(_armorOrderKeys(off), equals(_armorOrderKeys(offPlain)));
      // Negative: inferred must not beat matrix weight.
      expect(inferredBonus >= matrixBonus, isFalse);
    });
  });

  group('fail-closed', () {
    test('unavailable synergy assets with toggle ON give stat-only order', () {
      final pool = _armorPoolFor(
        exoticHash: 101,
        exoticName: 'X',
        setKey: 'TechSec',
      );
      final standard = optimizeArmorCore(
        ArmorOptimizeRequest(
          candidates: pool,
          constraints: const KitConstraints(
            lockedExoticItemHash: 101,
            setBonusGoals: [
              SetBonusCoverageGoal(setBonusKey: 'TechSec', minPieces: 2),
            ],
          ),
          rankingMode: ArmorOptimizeRankingMode.standard,
          maxResults: 5,
        ),
      );
      final emptyProfile = buildSynergyProfile(
        input: const BuildSynergyProfileInput(matrixLoop: 'Scorch'),
        coverage: SynergyCoverageLoadResult.unavailable('missing'),
        buildLoops: BuildLoopsLoadResult.unavailable('missing'),
      );
      expect(emptyProfile.isEmpty, isTrue);
      final synergyUnavailable = optimizeArmorCore(
        ArmorOptimizeRequest(
          candidates: pool,
          constraints: const KitConstraints(
            lockedExoticItemHash: 101,
            setBonusGoals: [
              SetBonusCoverageGoal(setBonusKey: 'TechSec', minPieces: 2),
            ],
          ),
          rankingMode: ArmorOptimizeRankingMode.synergy,
          synergyTagWeights: {
            for (final t in emptyProfile.tags) t.tag.toLowerCase(): t.weight,
          },
          maxResults: 5,
        ),
      );
      expect(
        _armorOrderKeys(synergyUnavailable),
        equals(_armorOrderKeys(standard)),
      );
      expect(kSynergyDataUnavailableNote, equals('synergy data unavailable'));
      // Negative: must not invent a different top kit.
      expect(
        synergyUnavailable.combinations.first.pieces.first.instanceId !=
            standard.combinations.first.pieces.first.instanceId,
        isFalse,
      );
    });
  });

  group('set-first when synergy ON', () {
    test('set-matching kit outranks higher-stat non-match; OFF unchanged', () {
      final match = _kitWithSet(
        suffix: 'match',
        helmHash: 11,
        setKey: 'CODA',
        setCount: 4,
        grenade: 10,
      );
      final higherStats = _kitWithSet(
        suffix: 'hi',
        helmHash: 21,
        setKey: 'Other',
        setCount: 4,
        grenade: 40,
      );
      final preferred = const SynergyPreferredSetTarget(
        primaryGoals: [
          SetBonusCoverageGoal(setBonusKey: 'CODA', minPieces: 4),
        ],
        reason: 'test set-first',
      );
      final ctx = SynergyRankingContext(
        tagWeights: const {'strand': 5},
        itemTagsByHash: const {},
        preferredSet: preferred,
      );
      final on = rankArmorOptimizeCombinations(
        combinations: [higherStats, match],
        rankingMode: ArmorOptimizeRankingMode.synergy,
        priorities: const [ArmorStatName.grenade],
        synergyContext: ctx,
      );
      expect(on.first.pieces.any((p) => p.instanceId == 'h-match'), isTrue);
      // Negative: high-stat non-match must not win under set-first.
      expect(on.first.pieces.any((p) => p.instanceId == 'h-hi'), isFalse);

      final off = rankArmorOptimizeCombinations(
        combinations: [higherStats, match],
        rankingMode: ArmorOptimizeRankingMode.standard,
        priorities: const [ArmorStatName.grenade],
      );
      expect(off.first.pieces.any((p) => p.instanceId == 'h-hi'), isTrue);
    });

    test('alt set goals count as a match', () {
      final alt4 = _kitWithSet(
        suffix: 'alt',
        helmHash: 30,
        setKey: 'CODA',
        setCount: 4,
        grenade: 5,
      );
      final preferred = const SynergyPreferredSetTarget(
        primaryGoals: [
          SetBonusCoverageGoal(setBonusKey: 'Legacy', minPieces: 2),
          SetBonusCoverageGoal(setBonusKey: 'CODA', minPieces: 2),
        ],
        altGoals: [
          SetBonusCoverageGoal(setBonusKey: 'CODA', minPieces: 4),
        ],
      );
      expect(combinationMatchesPreferredSet(alt4, preferred), isTrue);
      // Negative: empty preferred must not match.
      expect(combinationMatchesPreferredSet(alt4, null), isFalse);
    });
  });

  group('synergy re-rank when stats tie', () {
    test('higher-origin shared tags sort ahead after equal stats', () {
      final pool = _tiedStatPool();
      final ctx = SynergyRankingContext(
        tagWeights: const {
          'scorch': 10,
          'jolt': 2,
        },
        itemTagsByHash: const {
          501: ['Scorch'],
          502: ['Jolt'],
          601: <String>[],
          602: <String>[],
          701: <String>[],
        },
      );
      final ranked = rankArmorOptimizeCombinations(
        combinations: pool,
        rankingMode: ArmorOptimizeRankingMode.synergy,
        synergyContext: ctx,
      );
      expect(ranked, hasLength(2));
      expect(ranked.first.pieces.any((p) => p.itemHash == 501), isTrue);
      expect(ranked.last.pieces.any((p) => p.itemHash == 502), isTrue);
      // Negative: Jolt kit must not rank first.
      expect(ranked.first.pieces.any((p) => p.itemHash == 502), isFalse);
    });
  });

  // Behavioral "panel leaves stores untouched" lives in windows_host
  // builds_optimize_controller_test (DBD-42 should-fix). Domain keeps a
  // fail-closed empty-kit smoke here.
  group('apply gate', () {
    test('empty optimizeArmorCore fails closed without kits', () {
      final response = optimizeArmorCore(
        const ArmorOptimizeRequest(candidates: []),
      );
      expect(response.combinations, isEmpty);
      expect(
        response.emptyReason?.code,
        ArmorOptimizeEmptyReasonCode.noClassArmor,
      );
      // Negative: empty optimize must not look like a confirmed apply kit.
      expect(
        response.emptyReason?.code == ArmorOptimizeEmptyReasonCode.noValidKits,
        isFalse,
      );
    });
  });
}

String _repoPath(String relative) => '../../../$relative';

List<String> _armorOrderKeys(ArmorOptimizeResponse r) => [
      for (final c in r.combinations)
        [
          for (final p in c.pieces) '${p.slot.wireName}:${p.instanceId}',
        ].join('|'),
    ];

List<String> _weaponOrderKeys(WeaponOptimizeResponse r) => [
      for (final c in r.combinations)
        [
          for (final p in c.picks) '${p.slot.wireName}:${p.item.instanceId}',
        ].join('|'),
    ];

List<CandidatePiece> _armorPoolFor({
  required int exoticHash,
  required String exoticName,
  required String setKey,
}) {
  CandidatePiece piece({
    required EquipmentSlot slot,
    required int hash,
    required String id,
    required Map<ArmorStatName, int> stats,
    bool exotic = false,
    String? name,
    String? setBonusKey,
  }) {
    return CandidatePiece(
      slot: slot,
      itemHash: hash,
      instanceId: id,
      itemName: name,
      isExotic: exotic,
      setBonusKey: setBonusKey,
      statValues: stats,
    );
  }

  final base = <ArmorStatName, int>{
    for (final s in ArmorStatName.all) s: 20,
  };
  final high = <ArmorStatName, int>{
    for (final s in ArmorStatName.all) s: 30,
  };
  return [
    piece(
      slot: EquipmentSlot.helmet,
      hash: 201,
      id: 'h1',
      stats: high,
      setBonusKey: setKey,
    ),
    piece(
      slot: EquipmentSlot.arms,
      hash: 202,
      id: 'a1',
      stats: high,
      setBonusKey: setKey,
    ),
    piece(
      slot: EquipmentSlot.chest,
      hash: 203,
      id: 'c1',
      stats: base,
      setBonusKey: setKey,
    ),
    piece(
      slot: EquipmentSlot.legs,
      hash: exoticHash,
      id: 'l1',
      stats: high,
      exotic: true,
      name: exoticName,
    ),
    piece(
      slot: EquipmentSlot.classItem,
      hash: 205,
      id: 'ci1',
      stats: base,
      setBonusKey: setKey,
    ),
    piece(
      slot: EquipmentSlot.helmet,
      hash: 301,
      id: 'h2',
      stats: base,
      setBonusKey: setKey,
    ),
    piece(
      slot: EquipmentSlot.arms,
      hash: 302,
      id: 'a2',
      stats: base,
      setBonusKey: setKey,
    ),
  ];
}

ArmorCombination _kitWithSet({
  required String suffix,
  required int helmHash,
  required String setKey,
  required int setCount,
  required int grenade,
}) {
  final stats = <ArmorStatName, int>{
    for (final s in ArmorStatName.all) s: grenade,
  };
  final armorSlots = [
    EquipmentSlot.helmet,
    EquipmentSlot.arms,
    EquipmentSlot.chest,
    EquipmentSlot.legs,
  ];
  final pieces = <ArmorOptimizePiece>[
    for (var i = 0; i < armorSlots.length; i++)
      ArmorOptimizePiece(
        slot: armorSlots[i],
        itemHash: helmHash + i,
        instanceId: '${armorSlots[i] == EquipmentSlot.helmet ? 'h' : 'p$i'}-$suffix',
        isExotic: false,
        setBonusKey: i < setCount ? setKey : 'Other',
        statValues: stats,
      ),
    ArmorOptimizePiece(
      slot: EquipmentSlot.classItem,
      itemHash: helmHash + 50,
      instanceId: 'ci-$suffix',
      isExotic: true,
      setBonusKey: 'X',
      statValues: stats,
    ),
  ];
  // Force helm id for assertions.
  pieces[0] = ArmorOptimizePiece(
    slot: EquipmentSlot.helmet,
    itemHash: helmHash,
    instanceId: 'h-$suffix',
    isExotic: false,
    setBonusKey: setCount > 0 ? setKey : 'Other',
    statValues: stats,
  );
  return ArmorCombination(
    pieces: pieces,
    estimatedStats: stats,
    incompleteEstimate: false,
    setBonusSummary: [
      SetBonusSummaryEntry(
        setBonusKey: setKey,
        pieceCount: setCount,
        active2pc: setCount >= 2,
        active4pc: setCount >= 4,
      ),
    ],
    reusePieceCount: 0,
    score: sumAllStats(stats),
    meetsSoftThresholds: true,
  );
}

List<ArmorCombination> _tiedStatPool() {
  Map<ArmorStatName, int> stats() => {
        for (final s in ArmorStatName.all) s: 25,
      };
  ArmorCombination kit(int helmHash, String suffix) {
    return ArmorCombination(
      pieces: [
        ArmorOptimizePiece(
          slot: EquipmentSlot.helmet,
          itemHash: helmHash,
          instanceId: 'h-$suffix',
          isExotic: false,
          statValues: stats(),
        ),
        ArmorOptimizePiece(
          slot: EquipmentSlot.arms,
          itemHash: 601,
          instanceId: 'a-$suffix',
          isExotic: false,
          statValues: stats(),
        ),
        ArmorOptimizePiece(
          slot: EquipmentSlot.chest,
          itemHash: 602,
          instanceId: 'c-$suffix',
          isExotic: false,
          statValues: stats(),
        ),
        ArmorOptimizePiece(
          slot: EquipmentSlot.legs,
          itemHash: 701,
          instanceId: 'l-$suffix',
          isExotic: true,
          statValues: stats(),
        ),
        ArmorOptimizePiece(
          slot: EquipmentSlot.classItem,
          itemHash: 702,
          instanceId: 'ci-$suffix',
          isExotic: false,
          statValues: stats(),
        ),
      ],
      estimatedStats: stats(),
      incompleteEstimate: false,
      setBonusSummary: const [],
      reusePieceCount: 0,
      score: sumAllStats(stats()),
      meetsSoftThresholds: true,
    );
  }

  return [kit(502, 'jolt'), kit(501, 'scorch')];
}

List<FillInInventoryItem> _weaponInventory() {
  FillInInventoryItem w({
    required EquipmentSlot slot,
    required int hash,
    required String id,
    required String name,
  }) {
    return FillInInventoryItem(
      instanceId: id,
      itemHash: hash,
      slot: slot,
      name: name,
      damageType: 'Solar',
      weaponType:
          slot == EquipmentSlot.heavy ? 'Rocket Launcher' : 'Hand Cannon',
      isExotic: false,
    );
  }

  return [
    w(slot: EquipmentSlot.primary, hash: 11, id: 'wp1', name: 'HC A'),
    w(slot: EquipmentSlot.primary, hash: 12, id: 'wp2', name: 'HC B'),
    w(slot: EquipmentSlot.special, hash: 21, id: 'ws1', name: 'GL A'),
    w(slot: EquipmentSlot.special, hash: 22, id: 'ws2', name: 'GL B'),
    w(slot: EquipmentSlot.heavy, hash: 31, id: 'wh1', name: 'RL A'),
    w(slot: EquipmentSlot.heavy, hash: 32, id: 'wh2', name: 'RL B'),
  ];
}
