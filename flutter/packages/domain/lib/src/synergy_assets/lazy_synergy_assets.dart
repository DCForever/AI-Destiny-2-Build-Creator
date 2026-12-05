import 'build_loops.dart';
import 'parse_build_loops.dart';
import 'parse_synergy_coverage.dart';
import 'synergy_coverage.dart';

/// Reads a named synergy asset as UTF-8 text.
///
/// Injected by the host (Flutter `rootBundle`) or tests. Domain stays pure.
typedef SynergyAssetTextReader = Future<String> Function(String assetKey);

/// Lazy, fail-closed loader for bundled synergy assets.
///
/// Nothing parses until [loadCoverageTable] / [loadBuildLoops] is called.
/// Results are cached; unavailable outcomes stay unavailable (synergy off).
class LazySynergyAssets {
  LazySynergyAssets({required SynergyAssetTextReader readText})
      : _readText = readText;

  final SynergyAssetTextReader _readText;

  SynergyCoverageLoadResult? _coverage;
  BuildLoopsLoadResult? _loops;

  /// True after a coverage load was requested (whether ok or unavailable).
  bool get didLoadCoverage => _coverage != null;

  /// True after a build-loops load was requested.
  bool get didLoadBuildLoops => _loops != null;

  Future<SynergyCoverageLoadResult> loadCoverageTable({
    String assetKey = kSynergyCoverageTableAssetKey,
  }) async {
    final cached = _coverage;
    if (cached != null) return cached;
    try {
      final text = await _readText(assetKey);
      _coverage = parseSynergyCoverageTable(text);
    } catch (_) {
      _coverage = SynergyCoverageLoadResult.unavailable('asset read failed');
    }
    return _coverage!;
  }

  Future<BuildLoopsLoadResult> loadBuildLoops({
    String assetKey = kSynergyBuildLoopsAssetKey,
  }) async {
    final cached = _loops;
    if (cached != null) return cached;
    try {
      final text = await _readText(assetKey);
      _loops = parseBuildLoopIndex(text);
    } catch (_) {
      _loops = BuildLoopsLoadResult.unavailable('asset read failed');
    }
    return _loops!;
  }
}
