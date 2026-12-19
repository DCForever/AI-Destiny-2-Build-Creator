/// Characterization tests for the Builds Optimize validation harness.
///
/// Locks behavior that is correct on main today. Does not assert known buggy
/// behaviors (those land with their fix PRs). Tests only — no production edits.
library;

import 'package:destiny2_domain/destiny2_domain.dart';
import 'package:destiny2_windows_host/builds_mock/builds_mock_models.dart';
import 'package:destiny2_windows_host/optimize/builds_optimize_controller.dart';
import 'package:flutter_test/flutter_test.dart';

import 'support/optimizer_bruteforce_oracle.dart';
import 'support/optimizer_request_capture.dart';
import 'support/optimizer_test_pool.dart';

void main() {
  MockBuild harnessBuild({
    List<MockSetBonus> setBonuses = const [],
    List<MockStatTotal> stats = const [],
  }) {
    return MockBuild(
      id: 'harness-opt-1',
      name: 'Harness Optimize',
      subclass: 'Strand',
      exoticArmor: 'Harness Exotic Legs',
      exoticWeapon: '',
      slots: const [
        MockSlotAssignment(
          slot: 'legs',
          setId: 'exotic',
          pieceName: 'Harness Exotic Legs',
          isExoticSlot: true,
        ),
      ],
      loop: '',
      artifact: const MockArtifact(name: '—', season: '—'),
      setBonuses: setBonuses,
      stats: stats,
    );
  }

  test('harness captures the request Builds Optimize sends', () async {
    final capture = OptimizerRequestCapture();
    final pool = warlockHarnessPool();
    final setKeys = warlockHarnessSetKeyByItemHash();
    final c = BuildsOptimizeController(
      loadArmorItems: () async => pool,
      setBonusKeyByItemHash: setKeys,
      optimizeRunner: capture.runner,
    );
    await c.refreshArmorCsv();

    await c.runOptimize(
      build: harnessBuild(
        setBonuses: const [
          MockSetBonus(
            setId: 'Techsec',
            setName: 'Techsec',
            pieces: 4,
            tier: '4pc',
            text: '4pc Techsec',
          ),
        ],
      ),
      mode: BuildsOptimizeMode.panel,
    );

    expect(capture.requests, hasLength(1));
    expect(capture.requests.single.constraints.setBonusGoals, [
      const SetBonusCoverageGoal(setBonusKey: 'Techsec', minPieces: 4),
    ]);
  });

  test('build with preferred stats sends them as soft thresholds', () async {
    final capture = OptimizerRequestCapture();
    final pool = warlockHarnessPool();
    final c = BuildsOptimizeController(
      loadArmorItems: () async => pool,
      setBonusKeyByItemHash: warlockHarnessSetKeyByItemHash(),
      optimizeRunner: capture.runner,
    );
    await c.refreshArmorCsv();

    const preferred = {
      ArmorStatName.health: 30,
      ArmorStatName.melee: 20,
      ArmorStatName.weapons: 110,
    };
    await c.runOptimize(
      build: harnessBuild(
        stats: const [
          MockStatTotal(id: MockStatId.health, value: 30),
          MockStatTotal(id: MockStatId.melee, value: 20),
          MockStatTotal(id: MockStatId.weapons, value: 110),
        ],
      ),
      mode: BuildsOptimizeMode.panel,
    );

    expect(capture.requests, hasLength(1));
    final request = capture.requests.single;
    expect(request.statThresholds, preferred);
    expect(request.requireThresholds, isFalse);
  });

  test(
    'domain locked exotic constraint returns only kits with that exotic',
    () {
      const lockedHash = 9001;
      final candidates = lockedExoticHarnessCandidates(
        lockedExoticHash: lockedHash,
      );
      final response = optimizeArmorCore(
        ArmorOptimizeRequest(
          candidates: candidates,
          constraints: const KitConstraints(lockedExoticItemHash: lockedHash),
          maxResults: 50,
        ),
      );

      // Locked exotic helmet × 2 arms × flat chest/legs/class = 2 kits
      // (legendary helmet path is excluded by the lock).
      expect(response.combinations, hasLength(2));
      for (final combo in response.combinations) {
        expect(
          combo.pieces.any((p) => p.itemHash == lockedHash),
          isTrue,
          reason: 'every kit must include locked exotic hash $lockedHash',
        );
      }
    },
  );

  test(
    'small pool: optimizer top kit matches brute-force oracle by total stats',
    () {
      final items = warlockTotalStatsOraclePool();
      final candidates = candidatesFromDimArmorItems(
        items: items,
        guardianClass: GuardianClass.warlock,
      );

      final response = optimizeArmorCore(
        ArmorOptimizeRequest(
          candidates: candidates,
          maxResults: 50,
        ),
      );
      // 2^5 kits, no dual exotic.
      expect(response.combinations, hasLength(32));

      final oracle = bruteForceOracleByTotalStats(candidates: candidates);
      expect(oracle, hasLength(32));

      expect(
        oracleKitInstanceKey(response.combinations.first),
        oracleKitInstanceKey(oracle.first),
      );
      expect(
        sumAllStats(response.combinations.first.estimatedStats),
        sumAllStats(oracle.first.estimatedStats),
      );
    },
  );
}
