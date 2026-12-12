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
    buildId: row.buildId,
    possibleReplacementFor: row.possibleReplacementFor,
    creator: creator,
    dimLink: row.dimLink,
    armorSetProposal: row.armorSetProposal,
    setBonusUnresolvedNote: unresolved,
    does: row.does,
    note: row.note,
    usesWeaponNames: uses.toList(growable: false),
    aspectNames: List<String>.from(row.aspectNames),
    fragmentNames: List<String>.from(row.fragmentNames),
    modNames: List<String>.from(row.modNames),
    creatorClaims: List<CreatorClaim>.from(row.creatorClaims),
  );
}

/// Fill aspect/fragment/mod names from a matched DIM loadout when empty.
///
/// Matrix rows often omit plug arrays; compiled DIM cache carries them.
MockBuild enrichMockBuildPlugsFromDim(
  MockBuild build,
  CachedDimLoadout? loadout,
) {
  if (loadout == null) return build;
  final split = splitSubclassPlugNames([
    for (final p in loadout.subclassPlugs)
      if (p.name.trim().isNotEmpty) p.name.trim(),
  ]);
  final mods = [
    for (final m in loadout.mods)
      if (m.name.trim().isNotEmpty) m.name.trim(),
  ];
  return build.copyWith(
    aspectNames:
        build.aspectNames.isNotEmpty ? build.aspectNames : split.aspects,
    fragmentNames: build.fragmentNames.isNotEmpty
        ? build.fragmentNames
        : split.fragments,
    modNames: build.modNames.isNotEmpty ? build.modNames : mods,
  );
}

/// Peer corpus row for plug recommendations (matrix fields, else DIM).
PlugPeerCorpusEntry plugPeerCorpusEntryForBuild(
  MockBuild build, {
  CachedDimLoadout? loadout,
}) {
  final enriched = enrichMockBuildPlugsFromDim(build, loadout);
  return PlugPeerCorpusEntry(
    id: enriched.id,
    exoticName: enriched.exoticArmor.isNotEmpty
        ? enriched.exoticArmor
        : enriched.exoticWeapon,
    subclassKey: enriched.subclass,
    name: enriched.name,
    loop: enriched.loop,
    does: enriched.does,
    note: enriched.note,
    aspectNames: enriched.aspectNames,
    fragmentNames: enriched.fragmentNames,
    modNames: enriched.modNames,
  );
}

String _subclassLabel(WarlockMatrixBuild row) {
  if (row.subclassRecognized) return warlockSubclassLabel(row.subclassKey);
  final raw = row.subclassKey.trim();
  return raw.isEmpty ? 'Unresolved' : raw;
}
