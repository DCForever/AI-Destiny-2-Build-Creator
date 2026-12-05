/// Creator-loadout optimizer benchmark (DBD-35).
///
/// Loads the checked-in snapshot (no network), runs optimizeArmorCore against
/// a deterministic synthetic Warlock pool, asserts the regression floor, and
/// optionally writes JSON/Markdown reports when CREATOR_BENCHMARK_OUT is set.
library;

import 'dart:convert';
import 'dart:io';

import 'package:destiny2_domain/destiny2_domain.dart';
import 'package:test/test.dart';

void main() {
  final fixture = File('test/fixtures/benchmark/creator_targets.json');

  group('creator benchmark snapshot', () {
    test('fixture exists and parses non-empty kept builds', () {
      expect(
        fixture.existsSync(),
        isTrue,
        reason: 'Run scripts/benchmark/snapshot-creator-targets.mjs once',
      );
      final doc =
          jsonDecode(fixture.readAsStringSync()) as Map<String, Object?>;
      final targets = parseCreatorBenchmarkTargets(doc);
      expect(targets, isNotEmpty);
      expect(targets.every((t) => t.setGoals.isNotEmpty), isTrue);
      // Negative: a made-up dim id must not be in the snapshot.
      expect(targets.any((t) => t.dimId == '__missing_dim__'), isFalse);
    });
  });

  group('ranking mode seam', () {
    test('synergy mode currently matches standard ordering (toggle off path)', () {
      final pool = syntheticPoolForCreatorTarget(
        const CreatorBenchmarkTarget(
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
        ),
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
      expect(synergy.combinations, isNotEmpty);
      expect(
        synergy.combinations.first.pieces.map((p) => p.instanceId).toList(),
        standard.combinations.first.pieces.map((p) => p.instanceId).toList(),
      );
      // Negative: empty candidates must not silently pass.
      final empty = optimizeArmorCore(
        const ArmorOptimizeRequest(
          candidates: [],
          rankingMode: ArmorOptimizeRankingMode.synergy,
        ),
      );
      expect(empty.combinations, isEmpty);
      expect(empty.emptyReason, isNotNull);
    });
  });

  group('creator benchmark run', () {
    test('pass rate meets regression floor (standard ranking)', () {
      expect(fixture.existsSync(), isTrue);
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
      expect(
        report.passRate,
        greaterThanOrEqualTo(kCreatorBenchmarkPassRateFloor),
        reason:
            'passRate=${report.passRate} floor=$kCreatorBenchmarkPassRateFloor '
            'failures=${report.failures.length} bugs=${report.bugs.length}',
      );
      // Negative: floor itself must be a real gate, not 0.
      expect(kCreatorBenchmarkPassRateFloor, greaterThan(0.5));
      expect(report.passRate, isNot(equals(0)));
    });
  });
}
