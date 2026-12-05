import '../dim_loadouts/cached_dim_loadout.dart';
import '../models/kit.dart';
import '../models/library.dart';
import '../warlock_matrix/warlock_matrix_build.dart';

/// Provenance of a synergy tag inside a [BuildSynergyProfile].
///
/// Order defines tie-break precedence when multiple sources emit the same tag:
/// `matrixLoop > quotedLoop > does > note > kit > inferredLoop`.
enum SynergyTagOrigin {
  matrixLoop('matrix_loop'),
  quotedLoop('quoted_loop'),
  does('does'),
  note('note'),
  kit('kit'),
  inferredLoop('inferred_loop');

  const SynergyTagOrigin(this.wireName);

  final String wireName;

  bool get isLoopOrigin =>
      this == matrixLoop || this == quotedLoop || this == inferredLoop;
}

/// Single const weight table for synergy tag origins.
///
/// Invariant: `matrix_loop == quoted_loop > does/note/kit > inferred_loop`.
/// An inferred-only tag can never outweigh a matrix or quoted tag.
const Map<SynergyTagOrigin, int> kSynergyOriginWeights =
    <SynergyTagOrigin, int>{
  SynergyTagOrigin.matrixLoop: 10,
  SynergyTagOrigin.quotedLoop: 10,
  SynergyTagOrigin.does: 5,
  SynergyTagOrigin.note: 5,
  SynergyTagOrigin.kit: 5,
  SynergyTagOrigin.inferredLoop: 2,
};

/// One synergy tag in a build's in-memory profile with its winning origin/weight.
class SynergyProfileTag {
  const SynergyProfileTag({
    required this.tag,
    required this.origin,
    required this.weight,
  });

  final String tag;
  final SynergyTagOrigin origin;
  final int weight;

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is SynergyProfileTag &&
          other.tag == tag &&
          other.origin == origin &&
          other.weight == weight;

  @override
  int get hashCode => Object.hash(tag, origin, weight);
}

/// Per-build in-memory synergy profile (immutable, deterministic, no I/O).
class BuildSynergyProfile {
  BuildSynergyProfile(List<SynergyProfileTag> tags)
      : tags = List<SynergyProfileTag>.unmodifiable(tags),
        _byKey = Map<String, SynergyProfileTag>.unmodifiable({
          for (final entry in tags) entry.tag.toLowerCase(): entry,
        });

  const BuildSynergyProfile.empty()
      : tags = const <SynergyProfileTag>[],
        _byKey = const <String, SynergyProfileTag>{};

  final List<SynergyProfileTag> tags;
  final Map<String, SynergyProfileTag> _byKey;

  bool get isEmpty => tags.isEmpty;
  bool get isNotEmpty => tags.isNotEmpty;
  int get length => tags.length;

  SynergyProfileTag? tagFor(String tag) => _byKey[tag.trim().toLowerCase()];

  bool hasTag(String tag) => _byKey.containsKey(tag.trim().toLowerCase());

  int weightOf(String tag) => tagFor(tag)?.weight ?? 0;
}

/// Pure in-memory inputs used to compute a [BuildSynergyProfile].
class BuildSynergyProfileInput {
  const BuildSynergyProfileInput({
    this.matrixLoop,
    this.does,
    this.note,
    this.sourceUrl,
    this.subclassKey,
    this.subclassKit,
    this.exoticArmorName,
    this.exoticArmorHash,
    this.exoticWeaponName,
    this.exoticWeaponHash,
    this.modNames = const <String>[],
    this.modHashes = const <int>[],
    this.perkNames = const <String>[],
    this.perkHashes = const <int>[],
    this.artifactPerkNames = const <String>[],
    this.artifactPerkHashes = const <int>[],
  });

  /// Convenience builder from a [WarlockMatrixBuild] plus optional model data.
  factory BuildSynergyProfileInput.fromWarlockMatrix(
    WarlockMatrixBuild matrix, {
    Build? build,
    Variant? variant,
    CachedDimLoadout? dimLoadout,
    List<String> modNames = const <String>[],
    List<int> modHashes = const <int>[],
    List<String> perkNames = const <String>[],
    List<int> perkHashes = const <int>[],
    List<String> artifactPerkNames = const <String>[],
    List<int> artifactPerkHashes = const <int>[],
  }) {
    final mergedModNames = <String>[
      ...modNames,
      if (dimLoadout != null) ...dimLoadout.mods.map((m) => m.name),
    ];
    final mergedModHashes = <int>[
      ...modHashes,
      if (dimLoadout != null) ...dimLoadout.mods.map((m) => m.hash),
    ];
    final mergedPerkNames = <String>[
      ...perkNames,
      if (dimLoadout != null) ...dimLoadout.subclassPlugs.map((p) => p.name),
    ];
    final mergedPerkHashes = <int>[
      ...perkHashes,
      if (dimLoadout != null) ...dimLoadout.subclassPlugs.map((p) => p.hash),
    ];
    final mergedArtifactNames = <String>[
      ...artifactPerkNames,
      if (dimLoadout != null) ...dimLoadout.artifactPerks.map((a) => a.name),
    ];
    final mergedArtifactHashes = <int>[
      ...artifactPerkHashes,
      if (variant != null) ...variant.artifactConfig,
      if (dimLoadout != null) ...dimLoadout.artifactPerks.map((a) => a.hash),
    ];
    return BuildSynergyProfileInput(
      matrixLoop: matrix.loop,
      does: matrix.does,
      note: matrix.note,
      sourceUrl: matrix.youtubeUrl,
      subclassKey: matrix.subclassKey,
      subclassKit: variant?.subclassKit ?? build?.subclass,
      exoticArmorName: build?.exoticArmorName ??
          dimLoadout?.exotic?.name ??
          (matrix.isWeaponExotic ? null : matrix.exoticName),
      exoticArmorHash: build?.exoticArmorHash ?? dimLoadout?.exotic?.hash,
      exoticWeaponName: variant?.exoticWeaponName ??
          build?.exoticWeaponName ??
          (matrix.isWeaponExotic ? matrix.exoticName : null),
      exoticWeaponHash: variant?.exoticWeaponHash ?? build?.exoticWeaponHash,
      modNames: mergedModNames,
      modHashes: mergedModHashes,
      perkNames: mergedPerkNames,
      perkHashes: mergedPerkHashes,
      artifactPerkNames: mergedArtifactNames,
      artifactPerkHashes: mergedArtifactHashes,
    );
  }

  final String? matrixLoop;
  final String? does;
  final String? note;
  final String? sourceUrl;
  final String? subclassKey;
  final SubclassKit? subclassKit;
  final String? exoticArmorName;
  final int? exoticArmorHash;
  final String? exoticWeaponName;
  final int? exoticWeaponHash;
  final List<String> modNames;
  final List<int> modHashes;
  final List<String> perkNames;
  final List<int> perkHashes;
  final List<String> artifactPerkNames;
  final List<int> artifactPerkHashes;
}
