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
    test('synergy mode currently matches standard ordering', () {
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

  group('creator benchmark run', () {
    test('mean graded score meets regression floor (standard)', () {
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
}
