import 'dart:io';

import 'package:destiny2_app/destiny2_app.dart';
import 'package:destiny2_db/destiny2_db.dart';
import 'package:destiny2_domain/destiny2_domain.dart';
import 'package:test/test.dart';

/// DBD-40 persistence round-trip + app/db source ban on equip/move/Bungie.
void main() {
  late AppDatabase db;

  setUp(() {
    db = AppDatabase.memory();
  });

  tearDown(() async {
    await db.close();
  });

  Future<int> seedUser() => insertUser(
        db,
        bungieMembershipId: 'm-dbd40-rt',
        membershipType: 3,
        displayName: 'DBD40',
      );

  test('DBD-40 persistence round-trip: create → active → list → reload',
      () async {
    final userId = await seedUser();
    const columns = [
      RollTargetColumn(
        columnKey: 'socket_3',
        preferredPlugHashes: {101, 102},
        avoidPlugHashes: {109},
      ),
      RollTargetColumn(
        columnKey: 'socket_4',
        preferredPlugHashes: {201},
        avoidPlugHashes: {209},
      ),
    ];

    final created = await createWeaponRollTarget(
      db,
      userId: userId,
      weaponKey: '900001',
      name: 'PvE',
      columns: columns,
      id: 'rt-dbd40-1',
      nowIso: '2026-12-04T19:31:00.000Z',
    );
    expect(created.id, 'rt-dbd40-1');
    expect(created.name, 'PvE');
    expect(created.columns, hasLength(2));
    expect(created.columns[0].preferredPlugHashes, {101, 102});
    expect(created.columns[0].avoidPlugHashes, {109});

    await setActiveWeaponRollTarget(
      db,
      userId: userId,
      weaponKey: '900001',
      targetId: created.id,
      nowIso: '2026-12-04T19:31:00.000Z',
    );

    final listed = await listWeaponRollTargets(
      db,
      userId: userId,
      weaponKey: '900001',
    );
    expect(listed.map((t) => t.id).toList(), ['rt-dbd40-1']);

    final active = await getActiveWeaponRollTarget(
      db,
      userId: userId,
      weaponKey: '900001',
    );
    expect(active!.id, 'rt-dbd40-1');
    expect(active.columns[1].preferredPlugHashes, {201});
    expect(active.columns[1].avoidPlugHashes, {209});

    // Soft rank through use-case wrapper — still no equip.
    final ranked = rankOwnedForRollTarget(
      active,
      const [
        RollTargetInstanceInput(
          instanceId: 'copy-b',
          plugsByColumn: {
            'socket_3': {101},
            'socket_4': {201},
          },
          power: 1700,
        ),
        RollTargetInstanceInput(
          instanceId: 'copy-a',
          plugsByColumn: {
            'socket_3': {109},
            'socket_4': {209},
          },
          power: 1900,
        ),
      ],
    );
    expect(
      ranked.map((r) => r.instance.instanceId).toList(),
      ['copy-b', 'copy-a'],
    );
    expect(ranked[0].match.preferredMatched, 2);
    expect(ranked[0].match.avoidHits, 0);
    expect(ranked[1].match.preferredMatched, 0);
    expect(ranked[1].match.avoidHits, 2);
  });

  test('skeptic_dbd40_app_db_roll_target_sources_ban_bungie_writes', () {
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
      File('lib/src/roll_target_use_cases.dart'),
      File('../db/lib/src/repos/roll_target_repository.dart'),
    ];
    expect(roots, hasLength(2));

    final useCasesSrc = roots[0].readAsStringSync();
    final repoSrc = roots[1].readAsStringSync();
    // Prove we scanned the real roll-target use-case + Drift repo sources.
    expect(useCasesSrc.contains('rankOwnedForRollTarget'), isTrue);
    expect(useCasesSrc.contains('createWeaponRollTarget'), isTrue);
    expect(repoSrc.contains('createRollTarget'), isTrue);
    expect(repoSrc.contains('WeaponRollTargetsCompanion'), isTrue);
    expect(useCasesSrc.length, greaterThan(400));
    expect(repoSrc.length, greaterThan(400));

    final violations = <String>[];
    for (final entry in [
      MapEntry(roots[0].path, useCasesSrc),
      MapEntry(roots[1].path, repoSrc),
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
