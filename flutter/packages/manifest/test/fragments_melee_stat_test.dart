/// BUG-20261218-020 regression: fragment Melee uses Armor 3.0 hash 4244567218.
library;

import 'package:destiny2_manifest/destiny2_manifest.dart';
import 'package:test/test.dart';

import 'fixtures/raw_tables.dart';

Future<Map<String, dynamic>> Function(String) loaderWith(
  Map<String, dynamic> extraItems,
) {
  return (String name) async {
    final table = await loadFixtureRawTable(name);
    if (name != 'DestinyInventoryItemDefinition') return table;
    return {...table, ...extraItems};
  };
}

Map<String, dynamic> fragment(int hash, String name, List<Map<String, Object>> stats) => {
      'hash': hash,
      'displayProperties': {'name': name},
      'itemTypeDisplayName': 'Void Fragment',
      'plug': {'plugCategoryIdentifier': 'shared.void.fragments'},
      'investmentStats': stats,
    };

void main() {
  test('fragment with Armor 3.0 Melee hash 4244567218 reports Melee modifier',
      () async {
    final records = await FragmentsExtractor().extract(loaderWith({
      '9101': fragment(9101, 'Synthetic Melee Fragment', [
        {'statTypeHash': 4244567218, 'value': -10},
      ]),
    }));
    final frag = records
        .cast<FragmentRecord>()
        .firstWhere((r) => r.name == 'Synthetic Melee Fragment');
    expect(
      frag.statModifiers['Melee'],
      -10,
      reason: 'BUG-020: fragments.dart maps 4244567560, not Melee 4244567218',
    );
  });
}
