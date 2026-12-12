import 'package:destiny2_windows_host/builds_mock/builds_mock_build_id_links.dart';
import 'package:destiny2_windows_host/builds_mock/builds_mock_models.dart';
import 'package:flutter_test/flutter_test.dart';

MockBuild _build({
  required String rowId,
  required String? buildId,
  bool armor = false,
  String? possibleReplacementFor,
}) {
  return MockBuild(
    id: rowId,
    buildId: buildId,
    possibleReplacementFor: possibleReplacementFor,
    name: rowId,
    subclass: 'Prismatic',
    exoticArmor: armor ? 'Synthetic Armor' : '',
    exoticWeapon: armor ? '' : 'Synthetic Weapon',
    slots: const [],
    loop: 'Synthetic',
    artifact: const MockArtifact(name: '—', season: '—'),
    setBonuses: const [],
    stats: const [],
  );
}

void main() {
  test('duplicate IDs prefer exotic armor row, otherwise first row', () {
    final links = MockBuildIdLinks.fromBuilds([
      _build(rowId: 'matrix_weapon', buildId: 'wlk-0068'),
      _build(rowId: 'matrix_armor', buildId: 'wlk-0068', armor: true),
      _build(rowId: 'matrix_first', buildId: 'wlk-0223'),
      _build(rowId: 'matrix_second', buildId: 'wlk-0223'),
    ]);

    expect(links.rowIdFor('wlk-0068'), 'matrix_armor');
    expect(links.rowIdFor('wlk-0223'), 'matrix_first');
  });

  test('dangling target returns null and reverse links are de-duplicated', () {
    final links = MockBuildIdLinks.fromBuilds([
      _build(
        rowId: 'matrix_source',
        buildId: 'wlk-1622',
        possibleReplacementFor: 'wlk-0068',
      ),
      _build(
        rowId: 'matrix_duplicate_source',
        buildId: 'wlk-1622',
        possibleReplacementFor: 'wlk-0068',
      ),
      _build(rowId: 'matrix_target', buildId: 'wlk-0068', armor: true),
    ]);

    expect(links.rowIdFor('wlk-9999'), isNull);
    expect(links.replacementsFor('wlk-0068'), ['wlk-1622']);
  });
}
