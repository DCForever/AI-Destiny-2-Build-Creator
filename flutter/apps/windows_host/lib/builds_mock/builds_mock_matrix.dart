import 'package:destiny2_domain/destiny2_domain.dart';

import 'builds_mock_models.dart';

/// Empty fixture used while the real matrix loads (or on missing/error).
BuildsMockFixture emptyBuildsMockFixture() {
  return const BuildsMockFixture(
    sets: [],
    builds: [],
    held: [],
    swaps: [],
  );
}

/// Map Warlock matrix rows into the Builds page fixture shape.
///
/// Mario's `armor_set_proposal` is kept on [MockBuild.armorSetProposal];
/// Optimize rematches it to catalog keys in [proposedSetBonusesFor].
BuildsMockFixture buildsMockFixtureFromMatrix(List<WarlockMatrixBuild> rows) {
  return BuildsMockFixture(
    sets: const [],
    builds: [
      for (var i = 0; i < rows.length; i++)
        mockBuildFromWarlockMatrix(rows[i], index: i),
    ],
    held: const [],
    swaps: const [],
  );
}

/// One matrix entry → [MockBuild] for the Builds list / filters / DIM bind.
MockBuild mockBuildFromWarlockMatrix(
  WarlockMatrixBuild row, {
  required int index,
}) {
  final creator = row.creator;
  final resolved = resolveArmorSetProposal(
    raw: row.armorSetProposal,
    catalogNames: const [],
  );
  // Catalog-backed goals land later via proposedSetBonusesFor; note only for
  // no-strong-fit / unparseable so the detail pane can show a reason.
  final unresolved = resolved.noStrongFit || resolved.unparseable
      ? resolved.unresolvedNote
      : null;
  // Display loop stays name · creator (OFF-path card copy unchanged). Mario
  // `loop` text is kept on [MockBuild.does]/[MockBuild.note] / Uses parse —
  // never overwrite the subtitle with synergy-only gameplay loop prose.
  final displayLoop = creator == null || creator.isEmpty
      ? row.name
      : '${row.name} · $creator';
  final uses = <String>{
    ...parseWeaponUsesFromNotes(row.note),
    ...parseWeaponUsesFromNotes(row.loop),
    ...parseWeaponUsesFromNotes(row.does),
  };
  return MockBuild(
    id: 'matrix_$index',
    name: row.name,
    subclass: _subclassLabel(row),
    exoticArmor: row.isWeaponExotic ? '' : row.exoticName,
    exoticWeapon: row.isWeaponExotic ? row.exoticName : '',
    slots: const [],
    loop: displayLoop,
    artifact: const MockArtifact(name: '—', season: '—'),
    setBonuses: const [],
    stats: const [],
    creator: creator,
    dimLink: row.dimLink,
    armorSetProposal: row.armorSetProposal,
    setBonusUnresolvedNote: unresolved,
    does: row.does,
    note: row.note,
    usesWeaponNames: uses.toList(growable: false),
  );
}

String _subclassLabel(WarlockMatrixBuild row) {
  if (row.subclassRecognized) return warlockSubclassLabel(row.subclassKey);
  final raw = row.subclassKey.trim();
  return raw.isEmpty ? 'Unresolved' : raw;
}
