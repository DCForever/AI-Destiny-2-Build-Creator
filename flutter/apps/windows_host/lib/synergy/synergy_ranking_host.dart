import 'package:destiny2_domain/destiny2_domain.dart';

import '../builds_mock/builds_mock_models.dart';
import 'synergy_asset_reader.dart';

/// Session helper: load bundled synergy assets only when ranking toggle is ON.
class SynergyRankingHost {
  SynergyRankingHost({LazySynergyAssets? assets})
      : _assets = assets ?? LazySynergyAssets(readText: readBundledSynergyAsset);

  final LazySynergyAssets _assets;

  SynergyCoverageLoadResult? _coverage;
  BuildLoopsLoadResult? _loops;
  SynergyTagIndex? _tagIndex;
  bool _loadFailed = false;
  List<ArmorSetCorpusEntry> _setCorpus = const [];

  bool get loadFailed => _loadFailed;
  bool get isReady =>
      _tagIndex != null &&
      _coverage != null &&
      _coverage!.isOk &&
      _loops != null &&
      _loops!.isOk;

  /// Read-only Mario / mock corpus for set derivation (never writes).
  void setArmorSetCorpus(List<ArmorSetCorpusEntry> corpus) {
    _setCorpus = List<ArmorSetCorpusEntry>.unmodifiable(corpus);
  }

  /// Derive preferred set from partial spec (exotic + subclass + keyword).
  DerivedArmorSetTarget deriveSetTarget({
    required String exoticName,
    required String subclassKey,
    required String keyword,
    Set<String> excludeIds = const {},
  }) {
    return deriveArmorSetFromSpec(
      exoticName: exoticName,
      subclassKey: subclassKey,
      keyword: keyword,
      corpus: _setCorpus,
      excludeIds: excludeIds,
    );
  }

  /// Lazy-parse coverage + loops once per session when the toggle turns on.
  Future<bool> ensureLoaded() async {
    if (isReady) return true;
    if (_loadFailed) return false;
    final coverage = await _assets.loadCoverageTable();
    final loops = await _assets.loadBuildLoops();
    if (coverage.isUnavailable || loops.isUnavailable) {
      _loadFailed = true;
      return false;
    }
    _coverage = coverage;
    _loops = loops;
    _tagIndex = SynergyTagIndex(coverage.table!);
    return true;
  }

  /// Ranking maps for a MockBuild + candidate hashes. Null when not loaded.
  SynergyRankingContext? contextForBuild({
    required MockBuild build,
    required Iterable<int> itemHashes,
    Map<int, String?> itemNamesByHash = const {},
  }) {
    if (!isReady) return null;
    final profile = buildSynergyProfile(
      input: BuildSynergyProfileInput(
        matrixLoop: build.loop,
        subclassKey: build.subclass,
        exoticArmorName: build.exoticArmor.isEmpty ? null : build.exoticArmor,
        exoticWeaponName:
            build.exoticWeapon.isEmpty ? null : build.exoticWeapon,
        artifactPerkNames: [
          for (final p in build.artifact.perks)
            if (p.trim().isNotEmpty) p.trim(),
        ],
      ),
      coverage: _coverage!,
      buildLoops: _loops!,
    );
    final itemTags = _tagIndex!.tagsByItemHash(
      itemHashes: itemHashes,
      itemNamesByHash: itemNamesByHash,
    );
    return SynergyRankingContext.fromProfile(
      profile: profile,
      itemTagsByHash: itemTags,
    );
  }

  /// Ranking maps for Finish/Sets optimize (no MockBuild — kit fields only).
  SynergyRankingContext? contextForKitFields({
    String? matrixLoop,
    String? subclassKey,
    String? exoticArmorName,
    required Iterable<int> itemHashes,
    Map<int, String?> itemNamesByHash = const {},
  }) {
    if (!isReady) return null;
    final profile = buildSynergyProfile(
      input: BuildSynergyProfileInput(
        matrixLoop: matrixLoop,
        subclassKey: subclassKey,
        exoticArmorName: exoticArmorName,
      ),
      coverage: _coverage!,
      buildLoops: _loops!,
    );
    final itemTags = _tagIndex!.tagsByItemHash(
      itemHashes: itemHashes,
      itemNamesByHash: itemNamesByHash,
    );
    return SynergyRankingContext.fromProfile(
      profile: profile,
      itemTagsByHash: itemTags,
    );
  }
}
