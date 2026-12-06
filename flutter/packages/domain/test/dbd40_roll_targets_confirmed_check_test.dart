import 'dart:io';

import 'package:destiny2_domain/destiny2_domain.dart';
import 'package:test/test.dart';

/// Daniel's confirmed check for DBD-40 (2026-12-04 ~11:31 AM PT):
/// fixture of owned weapons → preferred/avoid match counts, sort order,
/// exotics excluded, nothing equipped automatically.
///
/// Pure domain only — no Bungie network, OAuth, or inventory writes.
void main() {
  // Synthetic fixture hashes (not real inventory / instance ids).
  const prefTrait1 = 101;
  const prefTrait2 = 201;
  const avoidTrait1 = 109;
  const avoidTrait2 = 209;
  const neutral = 150;

  final target = WeaponRollTarget(
    id: 'rt-pve-fixture',
    userId: 'fixture-user',
    weaponKey: '900001',
    name: 'PvE',
    columns: const [
      RollTargetColumn(
        columnKey: 'socket_3',
        preferredPlugHashes: {prefTrait1},
        avoidPlugHashes: {avoidTrait1},
      ),
      RollTargetColumn(
        columnKey: 'socket_4',
        preferredPlugHashes: {prefTrait2},
        avoidPlugHashes: {avoidTrait2},
      ),
    ],
  );

  // Owned copies: perfect clean, partial clean, dirty (avoid hits).
  final owned = <RollTargetInstanceInput>[
    const RollTargetInstanceInput(
      instanceId: 'copy-dirty',
      plugsByColumn: {
        'socket_3': {prefTrait1, avoidTrait1},
        'socket_4': {avoidTrait2},
      },
      power: 1810,
    ),
    const RollTargetInstanceInput(
      instanceId: 'copy-perfect',
      plugsByColumn: {
        'socket_3': {prefTrait1},
        'socket_4': {prefTrait2},
      },
      power: 1700,
    ),
    const RollTargetInstanceInput(
      instanceId: 'copy-partial',
      plugsByColumn: {
        'socket_3': {prefTrait1},
        'socket_4': {neutral},
      },
      power: 1900,
    ),
  ];

  Set<int> _plugSet(Object? raw) {
    if (raw is int) return {raw};
    if (raw is Iterable) return Set<int>.from(raw.cast<int>());
    return {};
  }

  test('DBD-40 confirmed: exact preferred/avoid counts + best-first sort', () {
    final ranked = rankOwnedAgainstTarget(target, owned);

    expect(
      ranked.map((r) => r.instance.instanceId).toList(),
      ['copy-perfect', 'copy-partial', 'copy-dirty'],
      reason: 'preferredRatio desc → avoidHits asc → power/tier',
    );

    expect(ranked[0].match.preferredMatched, 2);
    expect(ranked[0].match.preferredScored, 2);
    expect(ranked[0].match.avoidHits, 0);
    expect(ranked[0].match.isPerfectPreferred, isTrue);
    expect(ranked[0].match.isCleanAvoid, isTrue);

    expect(ranked[1].match.preferredMatched, 1);
    expect(ranked[1].match.preferredScored, 2);
    expect(ranked[1].match.avoidHits, 0);
    expect(ranked[1].match.isPerfectPreferred, isFalse);

    // dirty: plugs {prefTrait1, avoidTrait1, avoidTrait2} on scored sockets →
    // preferredMatched 1 / preferredScored 3; avoidHits 2.
    expect(ranked[2].match.preferredMatched, 1);
    expect(ranked[2].match.preferredScored, 3);
    expect(ranked[2].match.avoidHits, 2);
    expect(ranked[2].match.isCleanAvoid, isFalse);
  });

  test('DBD-40 confirmed: exotics excluded (negative)', () {
    expect(weaponAllowsRollTargets(isExotic: true), isFalse);
    expect(weaponAllowsRollTargets(isExotic: false), isTrue);
    expect(
      () => validateRollTarget(target, isExotic: true),
      throwsA(
        isA<RollTargetValidationException>().having(
          (e) => e.code,
          'code',
          'ROLL_TARGET_EXOTIC_NOT_ALLOWED',
        ),
      ),
    );
    expect(
      () => assertRollTargetsAllowedForWeapon(isExotic: true),
      throwsA(isA<RollTargetValidationException>()),
    );
  });

  test('skeptic_dbd40_rank_never_mutates_owned_plugs', () {
    final before = {
      for (final i in owned)
        i.instanceId: {
          for (final e in i.plugsByColumn.entries) e.key: _plugSet(e.value),
        },
    };

    final ranked = rankOwnedAgainstTarget(target, owned);
    expect(ranked.map((r) => r.instance.instanceId).toList(), [
      'copy-perfect',
      'copy-partial',
      'copy-dirty',
    ]);

    // Soft scores only — ranking must not rewrite owned plugs.
    for (final i in owned) {
      final snap = before[i.instanceId]!;
      for (final e in i.plugsByColumn.entries) {
        expect(_plugSet(e.value), snap[e.key]);
      }
    }
  });

  test('skeptic_dbd40_roll_target_sources_ban_bungie_write_symbols', () {
    const banned = <String>[
      'BungieWriteClient',
      'HttpBungieWriteClient',
      'TransferItem',
      'EquipItem',
      'transferItem(',
      'equipItem(',
      'EquipItems',
      'dismantleItem',
      'DismantleItem',
      'package:http',
      'package:destiny2_bungie',
    ];
    final roots = <File>[
      File('lib/src/evaluators/roll_target_score.dart'),
      File('lib/src/models/roll_target.dart'),
    ];
    expect(roots, hasLength(2));

    final scoreSrc = roots[0].readAsStringSync();
    final modelSrc = roots[1].readAsStringSync();
    // Prove we scanned the real roll-target sources (not empty / wrong paths).
    expect(scoreSrc.contains('rankOwnedAgainstTarget'), isTrue);
    expect(scoreSrc.contains('scoreInstanceAgainstTarget'), isTrue);
    expect(modelSrc.contains('class WeaponRollTarget'), isTrue);
    expect(modelSrc.contains('preferredPlugHashes'), isTrue);
    expect(scoreSrc.length, greaterThan(500));
    expect(modelSrc.length, greaterThan(200));

    final violations = <String>[];
    for (final entry in [
      MapEntry(roots[0].path, scoreSrc),
      MapEntry(roots[1].path, modelSrc),
    ]) {
      for (final pattern in banned) {
        // Negative: each banned write/equip/network symbol must be absent.
        expect(
          entry.value.contains(pattern),
          isFalse,
          reason: '${entry.key} must not contain "$pattern"',
        );
        if (entry.value.contains(pattern)) {
          violations.add('${entry.key}: contains "$pattern"');
        }
      }
    }
    expect(violations, isEmpty);
  });
}
