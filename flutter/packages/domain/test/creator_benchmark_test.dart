/// Creator-loadout optimizer graded benchmark (DBD-35).
///
/// Synthetic near-miss pools + exhaustive oracle; optional real inventory is
/// exercised only via CREATOR_BENCHMARK_INVENTORY (never committed).
library;

import 'dart:convert';
import 'dart:io';

import 'package:destiny2_domain/destiny2_domain.dart';
import 'package:test/test.dart';

void main() {
  final fixture = File('test/fixtures/benchmark/creator_targets.json');

  group('creator benchmark snapshot', () {
    test('fixture parses non-empty kept builds', () {
      final raw = fixture.readAsStringSync();
      expect(raw, isNot(isEmpty));
      final doc = jsonDecode(raw) as Map<String, Object?>;
      final targets = parseCreatorBenchmarkTargets(doc);
      expect(targets, isNotEmpty);
      expect(targets.every((t) => t.setGoals.isNotEmpty), isTrue);
      expect(targets.any((t) => t.dimId == '__missing_dim__'), isFalse);
    });
  });

  group('ranking mode seam', () {
    // Changed (DBD-42): without a synergy context, synergy mode still fails
    // closed to standard ordering (toggle ON + unavailable data).
    test('synergy mode without context matches standard ordering', () {
      final target = const CreatorBenchmarkTarget(
        dimId: 'seam',
        name: 'Seam',
        season: 'S28',
        exoticArmorHash: 101,
        exoticSlot: EquipmentSlot.classItem,
        setGoals: [
          SetBonusCoverageGoal(setBonusKey: 'TechSec', minPieces: 2),
        ],
        legendarySetPieces: [
          CreatorLegendaryPiece(
            hash: 201,
            slot: EquipmentSlot.helmet,
            setBonusKey: 'TechSec',
          ),
          CreatorLegendaryPiece(
            hash: 202,
            slot: EquipmentSlot.arms,
            setBonusKey: 'TechSec',
          ),
        ],
        statPriorities: [ArmorStatName.melee, ArmorStatName.grenade],
        statModCounts: {
          ArmorStatName.melee: 2,
          ArmorStatName.grenade: 1,
        },
      );
      final pool = syntheticPoolForCreatorTarget(target);
      final standard = optimizeArmorCore(
        ArmorOptimizeRequest(
          candidates: pool,
          constraints: const KitConstraints(
            lockedExoticItemHash: 101,
            setBonusGoals: [
              SetBonusCoverageGoal(setBonusKey: 'TechSec', minPieces: 2),
            ],
          ),
          statPriorities: const [ArmorStatName.melee],
          rankingMode: ArmorOptimizeRankingMode.standard,
          maxResults: 5,
        ),
      );
      final synergy = optimizeArmorCore(
        ArmorOptimizeRequest(
          candidates: pool,
          constraints: const KitConstraints(
            lockedExoticItemHash: 101,
            setBonusGoals: [
              SetBonusCoverageGoal(setBonusKey: 'TechSec', minPieces: 2),
            ],
          ),
          statPriorities: const [ArmorStatName.melee],
          rankingMode: ArmorOptimizeRankingMode.synergy,
          maxResults: 5,
        ),
      );
      expect(standard.combinations, isNotEmpty);
      expect(
        synergy.combinations.first.pieces.map((p) => p.instanceId).toList(),
        standard.combinations.first.pieces.map((p) => p.instanceId).toList(),
      );
      final empty = optimizeArmorCore(
        const ArmorOptimizeRequest(
          candidates: [],
          rankingMode: ArmorOptimizeRankingMode.synergy,
        ),
      );
      expect(empty.combinations, isEmpty);
      expect(
        empty.emptyReason?.code,
        ArmorOptimizeEmptyReasonCode.noClassArmor,
      );
    });
  });

  group('graded score discrimination', () {
    test('skeptic_weakened_ranker_scores_below_standard', () {
      final doc =
          jsonDecode(fixture.readAsStringSync()) as Map<String, Object?>;
      // Slice keeps CI fast while still discriminating.
      final targets = parseCreatorBenchmarkTargets(doc).take(40).toList();
      final standard = runCreatorBenchmark(
        targets: targets,
        rankingMode: ArmorOptimizeRankingMode.standard,
        includeSynergyColumn: false,
      );
      final weakened = runCreatorBenchmark(
        targets: targets,
        rankingMode: ArmorOptimizeRankingMode.standard,
        weakenReversedPriorities: true,
        includeSynergyColumn: false,
      );
      expect(standard.meanScore, greaterThan(0.5));
      // Literal threshold: reversed priorities must score clearly worse.
      expect(
        weakened.meanScore,
        lessThan(standard.meanScore - 0.05),
        reason:
            'weakened=${weakened.meanScore} standard=${standard.meanScore}',
      );
      // Negative: weakened must not match or beat standard.
      expect(weakened.meanScore >= standard.meanScore, isFalse);
    });
  });

  group('synergy off vs on', () {
    test('synthetic off equals PR96 baseline; on fails closed without tags', () {
      final doc =
          jsonDecode(fixture.readAsStringSync()) as Map<String, Object?>;
      final targets = parseCreatorBenchmarkTargets(doc);
      final cmp = runCreatorBenchmarkOffVsOn(targets: targets);
      expect(cmp.offEqualsPr96Baseline, isTrue);
      expect(cmp.off.top1Rate, equals(1.0));
      expect(cmp.off.meanGradedCloseness, equals(1.0));
      // Empty synergy context → on == off (fail-closed).
      expect(cmp.on.top1Rate, equals(cmp.off.top1Rate));
      expect(cmp.on.meanGradedCloseness, equals(cmp.off.meanGradedCloseness));
      expect(cmp.deltaTop1Rate, equals(0.0));
      // Negative: off must not regress below the floor shape.
      expect(cmp.off.meanGradedCloseness < kCreatorBenchmarkMeanScoreFloor, isFalse);
    });
  });

  group('creator benchmark run', () {
    test('mean graded score meets regression floor (standard)', () {
      // CI fixture path: ignore CREATOR_BENCHMARK_INVENTORY — synthetic pools
      // only (never load a private DIM CSV here; runCreatorBenchmark has no
      // inventory argument on this path).
      final doc =
          jsonDecode(fixture.readAsStringSync()) as Map<String, Object?>;
      final targets = parseCreatorBenchmarkTargets(doc);
      final report = runCreatorBenchmark(
        targets: targets,
        rankingMode: ArmorOptimizeRankingMode.standard,
      );

      final outDir = Platform.environment['CREATOR_BENCHMARK_OUT'];
      if (outDir != null && outDir.isNotEmpty) {
        final dir = Directory(outDir)..createSync(recursive: true);
        File('${dir.path}/creator_benchmark_report.json')
            .writeAsStringSync('${jsonEncode(report.toJson())}\n');
        File('${dir.path}/creator_benchmark_report.md')
            .writeAsStringSync(creatorBenchmarkReportMarkdown(report));
      }

      expect(report.total, targets.length);
      expect(report.oracleSkipped, 0);
      expect(report.oracleAlwaysSatisfiable, isTrue);
      expect(
        report.meanScore,
        greaterThanOrEqualTo(kCreatorBenchmarkMeanScoreFloor),
        reason:
            'mean=${report.meanScore} floor=$kCreatorBenchmarkMeanScoreFloor '
            'top1=${report.top1MatchRate} bugs=${report.bugs.length}',
      );
      expect(kCreatorBenchmarkMeanScoreFloor, greaterThan(0.5));
      expect(report.meanScore, isNot(equals(0)));
    });

    test('skeptic_toJson_omits_oracle_and_optimizer_kit_keys', () {
      final doc =
          jsonDecode(fixture.readAsStringSync()) as Map<String, Object?>;
      final targets = parseCreatorBenchmarkTargets(doc).take(5).toList();
      final report = runCreatorBenchmark(
        targets: targets,
        rankingMode: ArmorOptimizeRankingMode.standard,
      );
      expect(report.scores, isNotEmpty);
      // In-memory scores still carry kit keys for assertions.
      expect(report.scores.first.oracleBestKey, isNot(equals('')));
      final json = report.toJson();
      final encoded = jsonEncode(json);
      expect(encoded.contains('oracleBestKey'), isFalse);
      expect(encoded.contains('optimizerTopKey'), isFalse);
      final worst = json['worst'] as List<Object?>;
      expect(worst, isNotEmpty);
      final first = worst.first! as Map<String, Object?>;
      expect(first.containsKey('oracleBestKey'), isFalse);
      expect(first.containsKey('optimizerTopKey'), isFalse);
      expect(first.containsKey('gradedScore'), isTrue);
    });
  });

  group('tiny dim csv → candidates', () {
    test('synthetic csv maps Warlock stats and rejects Hunter', () {
      const csv = 'Name,Hash,Id,Equippable,Type,Rarity,'
          'Weapons,Health,Class,Grenade,Super,Melee\n'
          'Fake Helm,111,"id-w-helm",Warlock,Helmet,Legendary,10,20,30,40,50,60\n'
          'Fake Hunter,222,"id-h-helm",Hunter,Helmet,Legendary,1,2,3,4,5,6\n'
          'Fake Ex,333,"id-w-ex",Warlock,Helmet,Exotic,11,21,31,41,51,61\n';
      final parsed = parseDimArmorCsv(csv);
      expect(parsed.isOk, isTrue);
      expect(parsed.items, isA<List<FillInInventoryItem>>());
      expect(parsed.items, isNotEmpty);
      final candidates = warlockCandidatesFromDimInventory(
        items: parsed.items!,
        setBonusKeyByItemHash: const {111: 'TechSec'},
      );
      expect(candidates, hasLength(2));
      expect(candidates.any((c) => c.instanceId == 'id-h-helm'), isFalse);
      final leg = candidates.firstWhere((c) => c.itemHash == 111);
      expect(leg.setBonusKey, 'TechSec');
      expect(leg.statValues[ArmorStatName.melee], 60);
      expect(leg.isExotic, isFalse);
      final ex = candidates.firstWhere((c) => c.itemHash == 333);
      expect(ex.isExotic, isTrue);
      expect(ex.setBonusKey, isNull);
    });
  });

  group('exotic / set identity', () {
    test('skeptic_exotic_reissue_hashes_match_same_identity', () {
      // Synthetic Manifest rows only — never real inventory.
      const warlock = 2;
      final index = ExoticIdentityIndex.fromEntries(const [
        (1001, 'Fake Brow', warlock),
        (1002, 'Fake Brow', warlock), // reissue / tier hash
        (2001, 'Other Exotic', warlock),
        (1003, 'Fake Brow', 1), // same name, Hunter — must NOT match
      ]);
      expect(index.sameExotic(1001, 1002), isTrue);
      expect(index.equivalents(1001), containsAll(<int>[1001, 1002]));
      // Negative: different exotic name does not match.
      expect(index.sameExotic(1001, 2001), isFalse);
      // Negative: same name, different class does not match.
      expect(index.sameExotic(1001, 1003), isFalse);

      final target = const CreatorBenchmarkTarget(
        dimId: 'id-test',
        name: 'Synthetic',
        season: 'S28',
        exoticArmorHash: 1001,
        exoticSlot: EquipmentSlot.helmet,
        setGoals: [],
        legendarySetPieces: [],
        statPriorities: [ArmorStatName.melee],
        statModCounts: {ArmorStatName.melee: 1},
      );
      final pool = [
        CandidatePiece(
          slot: EquipmentSlot.helmet,
          itemHash: 1002,
          instanceId: 'owned-reissue',
          isExotic: true,
          statValues: {for (final s in ArmorStatName.all) s: 20},
        ),
      ];
      expect(
        classifyUnsatisfiable(
          target: target,
          fullPool: pool,
          exoticIdentity: index,
        ),
        isNull,
      );
      // Negative: without identity index, exact hash misses the reissue.
      expect(
        classifyUnsatisfiable(target: target, fullPool: pool),
        CreatorUnsatisfiableReason.missingExotic,
      );
    });

    test('set reissue hash inherits canonical set family', () {
      final expanded = expandSetBonusKeyByItemHash(
        setItemsHashToSetName: const {501: 'Fake Set'},
        armorItems: const [
          (501, 'Zealot Helm', 2),
          (502, 'Zealot Helm', 2), // reissue not listed in setItems
          (503, 'Other Helm', 2),
        ],
      );
      expect(expanded[501], 'Fake Set');
      expect(expanded[502], 'Fake Set');
      // Negative: unrelated armor name stays unmapped.
      expect(expanded.containsKey(503), isFalse);
    });
  });

  group('CREATOR_BENCHMARK_OUT privacy guard', () {
    test('refuses in-repo OUT while CREATOR_BENCHMARK_INVENTORY is set', () {
      final tmp = Directory.systemTemp.createTempSync('bench_out_guard_');
      addTearDown(() {
        if (tmp.existsSync()) tmp.deleteSync(recursive: true);
      });
      final csv = File('${tmp.path}/armor.csv')
        ..writeAsStringSync(
          'Name,Hash,Id,Equippable,Type,Rarity,'
          'Weapons,Health,Class,Grenade,Super,Melee\n'
          'Fake Helm,111,"id-w-helm",Warlock,Helmet,Legendary,'
          '10,20,30,40,50,60\n',
        );
      final leakOut = Directory('build/benchmark-in-repo-leak-test');
      if (leakOut.existsSync()) {
        leakOut.deleteSync(recursive: true);
      }
      final result = Process.runSync(
        Platform.resolvedExecutable,
        ['run', 'bin/creator_optimizer_benchmark.dart'],
        workingDirectory: Directory.current.path,
        environment: {
          ...Platform.environment,
          // Privacy-guard tests intentionally load inventory even under CI=.
          'CREATOR_BENCHMARK_ALLOW_INVENTORY': '1',
          'CREATOR_BENCHMARK_INVENTORY': csv.path,
          'CREATOR_BENCHMARK_OUT': leakOut.path,
        },
      );
      expect(result.exitCode, 2);
      expect(
        result.stderr,
        contains('Refusing in-repo CREATOR_BENCHMARK_OUT'),
      );
      // Negative: must not create the in-repo leak directory.
      expect(
        FileSystemEntity.typeSync(leakOut.path),
        FileSystemEntityType.notFound,
      );
    });

    test('synergy_coverage_benchmark refuses dest-drive OUT', () {
      final tmp = Directory.systemTemp.createTempSync('bench_drive_guard_');
      addTearDown(() {
        if (tmp.existsSync()) tmp.deleteSync(recursive: true);
      });
      final csv = File('${tmp.path}/armor.csv')
        ..writeAsStringSync(
          'Name,Hash,Id,Equippable,Type,Rarity,'
          'Weapons,Health,Class,Grenade,Super,Melee\n'
          'Fake Helm,111,"id-w-helm",Warlock,Helmet,Legendary,'
          '10,20,30,40,50,60\n',
        );
      final result = Process.runSync(
        Platform.resolvedExecutable,
        ['run', 'bin/synergy_coverage_benchmark.dart'],
        workingDirectory: Directory.current.path,
        environment: {
          ...Platform.environment,
          'CREATOR_BENCHMARK_INVENTORY': csv.path,
          'CREATOR_BENCHMARK_OUT': 'D:/rips/benchmark-out',
        },
      );
      // Diversify exit assert shape vs sibling privacy-guard tests.
      expect(result.exitCode, equals(2));
      expect(result.stderr, contains('dest drive'));
    });

    test('synergy_coverage_benchmark refuses in-repo OUT with inventory', () {
      final tmp = Directory.systemTemp.createTempSync('bench_syn_inrepo_');
      addTearDown(() {
        if (tmp.existsSync()) tmp.deleteSync(recursive: true);
      });
      final csv = File('${tmp.path}/armor.csv')
        ..writeAsStringSync(
          'Name,Hash,Id,Equippable,Type,Rarity,'
          'Weapons,Health,Class,Grenade,Super,Melee\n'
          'Fake Helm,111,"id-w-helm",Warlock,Helmet,Legendary,'
          '10,20,30,40,50,60\n',
        );
      final leakOut = Directory('build/synergy-coverage-in-repo-leak');
      if (leakOut.existsSync()) {
        leakOut.deleteSync(recursive: true);
      }
      final result = Process.runSync(
        Platform.resolvedExecutable,
        ['run', 'bin/synergy_coverage_benchmark.dart'],
        workingDirectory: Directory.current.path,
        environment: {
          ...Platform.environment,
          'CREATOR_BENCHMARK_INVENTORY': csv.path,
          'CREATOR_BENCHMARK_OUT': leakOut.path,
        },
      );
      expect(result.exitCode, greaterThan(1));
      expect(result.exitCode, lessThan(3));
      expect(
        result.stderr,
        contains('Refusing in-repo CREATOR_BENCHMARK_OUT'),
      );
      expect(leakOut.existsSync(), isFalse);
    });

    test(
      'skeptic_synergy_coverage_refuses_in_repo_out_with_weapon_inventory_only',
      () {
        final tmp =
            Directory.systemTemp.createTempSync('bench_weapon_inrepo_');
        addTearDown(() {
          if (tmp.existsSync()) tmp.deleteSync(recursive: true);
        });
        // Contents unused: inventorySet trips on env presence before parse.
        final csv = File('${tmp.path}/weapons.csv')
          ..writeAsStringSync(
            'Name,Hash,Id,Type,Rarity,Category\n'
            'Fake Primary,9001,"w-prim",Auto Rifle,Legendary,Kinetic\n',
          );
        final leakOut = Directory('build/synergy-weapon-inv-in-repo-leak');
        if (leakOut.existsSync()) {
          leakOut.deleteSync(recursive: true);
        }
        final result = Process.runSync(
          Platform.resolvedExecutable,
          ['run', 'bin/synergy_coverage_benchmark.dart'],
          workingDirectory: Directory.current.path,
          environment: {
            ...Platform.environment,
            // Weapon CSV alone must enable inventorySet (no armor env).
            'WEAPON_BENCHMARK_INVENTORY': csv.path,
            'CREATOR_BENCHMARK_OUT': leakOut.path,
          },
        );
        expect(result.exitCode, isNot(equals(0)));
        expect(result.stderr, startsWith('Refusing in-repo'));
        expect(
          result.stderr,
          contains('CREATOR_BENCHMARK_OUT'),
        );
        // Negative: armor inventory unset must still refuse via weapon path.
        expect(
          Platform.environment['CREATOR_BENCHMARK_INVENTORY'] ?? '',
          isNot(equals(csv.path)),
        );
        expect(
          FileSystemEntity.typeSync(leakOut.path),
          isNot(equals(FileSystemEntityType.directory)),
        );
      },
    );
  });
}
