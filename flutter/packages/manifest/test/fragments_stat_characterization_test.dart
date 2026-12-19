/// Characterization: fragment investment-stat extraction returns a modifier map.
///
/// Uses an in-test fragment only (shared fixtures untouched). Does not assert
/// Melee-hash labeling — that regression belongs to BUG-20261218-020's fix PR.
library;

import 'package:destiny2_manifest/destiny2_manifest.dart';
import 'package:test/test.dart';

import 'fixtures/raw_tables.dart';

void main() {
  test('fragment stat modifier extraction runs and returns a map', () async {
    Future<Map<String, dynamic>> loadTable(String name) async {
      if (name == 'DestinyInventoryItemDefinition') {
        final items = Map<String, dynamic>.from(
          await loadFixtureRawTable(name),
        );
        // In-test fragment only — do not edit shared fixtures.
        // 392767087 is labeled "Resilience" in the fixture stat table (legacy).
        items['99001'] = {
          'hash': 99001,
          'displayProperties': {
            'name': 'Harness Fragment',
            'description': 'Characterization-only fragment.',
          },
          'itemTypeDisplayName': 'Void Fragment',
          'plug': {'plugCategoryIdentifier': 'shared.void.fragments'},
          'investmentStats': [
            {'statTypeHash': 392767087, 'value': 10},
          ],
        };
        return items;
      }
      return loadFixtureRawTable(name);
    }

    final records = await FragmentsExtractor().extract(loadTable);
    final harness = records.cast<FragmentRecord>().firstWhere(
          (r) => r.hash == 99001,
        );

    expect(harness.statModifiers, isA<Map<String, int>>());
    expect(harness.statModifiers, isNotEmpty);
    // Fixture labels 392767087 as Resilience (legacy name) — value 10.
    expect(harness.statModifiers['Resilience'], 10);
  });
}
