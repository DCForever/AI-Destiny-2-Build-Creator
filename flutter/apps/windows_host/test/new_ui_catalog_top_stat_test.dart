/// Follow-up #2: live TOP STAT from owned armor boards (synthetic only).
library;

import 'package:destiny2_db/destiny2_db.dart';
import 'package:destiny2_manifest/destiny2_manifest.dart';
import 'package:destiny2_windows_host/new_ui/catalog/new_ui_catalog_models.dart';
import 'package:flutter_test/flutter_test.dart';

CatalogInstanceProjection _copy({
  required String id,
  ArmorBaseStatBoard? armorStats,
}) {
  return CatalogInstanceProjection(
    instanceId: id,
    itemHash: 101,
    bucket: 'Helmet',
    location: 'Vault',
    power: 1800,
    armorStats: armorStats,
    syncedAt: '2026-01-01T00:00:00Z',
  );
}

void main() {
  test(
    'newUiTopStatFromOwnedCopies picks highest-total board then top stat '
    '(Name +N); no board stays em dash',
    () {
      // Empty / no boards → —
      expect(newUiTopStatFromOwnedCopies(const []), '—');
      expect(
        newUiTopStatFromOwnedCopies([
          _copy(id: 'a', armorStats: null),
          _copy(
            id: 'b',
            armorStats: const ArmorBaseStatBoard(stats: {}),
          ),
        ]),
        '—',
      );

      final lowTotal = _copy(
        id: 'low',
        armorStats: const ArmorBaseStatBoard(
          stats: {
            'Health': 20,
            'Melee': 10,
            'Grenade': 10,
            'Super': 10,
            'Class': 10,
            'Weapons': 10,
          },
          total: 70,
        ),
      );
      final highTotal = _copy(
        id: 'high',
        armorStats: const ArmorBaseStatBoard(
          stats: {
            'Health': 18,
            'Melee': 12,
            'Grenade': 24,
            'Super': 14,
            'Class': 16,
            'Weapons': 12,
          },
          total: 96,
        ),
      );
      expect(
        newUiTopStatFromOwnedCopies([lowTotal, highTotal]),
        'Grenade +24',
      );

      // Tie on board total: still pick highest single stat on the first
      // highest-total board kept (second equal total does not replace).
      final tieA = _copy(
        id: 'tie-a',
        armorStats: const ArmorBaseStatBoard(
          stats: {
            'Health': 24,
            'Melee': 10,
            'Grenade': 10,
            'Super': 10,
            'Class': 10,
            'Weapons': 10,
          },
          total: 74,
        ),
      );
      final tieB = _copy(
        id: 'tie-b',
        armorStats: const ArmorBaseStatBoard(
          stats: {
            'Health': 10,
            'Melee': 10,
            'Grenade': 10,
            'Super': 10,
            'Class': 24,
            'Weapons': 10,
          },
          total: 74,
        ),
      );
      expect(newUiTopStatFromOwnedCopies([tieA, tieB]), 'Health +24');

      // Tie on top stat value: armorBaseStatKeys order wins (Health before Class).
      final samePeak = _copy(
        id: 'peak',
        armorStats: const ArmorBaseStatBoard(
          stats: {
            'Health': 22,
            'Melee': 8,
            'Grenade': 8,
            'Super': 8,
            'Class': 22,
            'Weapons': 8,
          },
          total: 76,
        ),
      );
      expect(newUiTopStatFromOwnedCopies([samePeak]), 'Health +22');

      // Live row mapping uses ownedCopies; never invents when empty.
      const item = CatalogItem(
        hash: 101,
        name: 'Channeling Cowl (CODA)',
        slot: 'Helmet',
        isExotic: false,
        owned: true,
        ownedCount: 2,
      );
      expect(newUiCatalogRowFromItem(item).topStat, '—');
      expect(
        newUiCatalogRowFromItem(item, ownedCopies: [highTotal]).topStat,
        'Grenade +24',
      );
      // Negative: instance IDs must not appear in the label.
      expect(
        newUiCatalogRowFromItem(item, ownedCopies: [highTotal]).topStat,
        isNot(contains('high')),
      );
    },
  );
}
