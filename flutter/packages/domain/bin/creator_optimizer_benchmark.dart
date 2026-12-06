/// Runnable creator-loadout optimizer benchmark (DBD-35).
///
/// Offline by default (checked-in snapshot + synthetic pools). Optional real
/// inventory via `CREATOR_BENCHMARK_INVENTORY` (DIM armor CSV path). Never
/// commit that CSV — reports with real inventory must write outside the repo.
///
/// Usage (cwd = flutter/packages/domain):
///   dart run bin/creator_optimizer_benchmark.dart
///   CREATOR_BENCHMARK_OUT=build/benchmark dart run bin/creator_optimizer_benchmark.dart
///   CREATOR_BENCHMARK_INVENTORY=/path/to/dim-armor.csv \
///     CREATOR_BENCHMARK_OUT=/cursor/stores/bot/destiny-private/benchmark-out \
///     MANIFEST_SET_CACHE=/tmp/bungie-manifest/sets.json \
///     MANIFEST_ITEMS_CACHE=/tmp/bungie-manifest/items.json \
///     dart run bin/creator_optimizer_benchmark.dart
library;

import 'dart:convert';
import 'dart:io';

import 'package:destiny2_domain/destiny2_domain.dart';

Future<void> main(List<String> args) async {
  final packageRoot = Directory.current;
  final fixture = File.fromUri(
    packageRoot.uri.resolve('test/fixtures/benchmark/creator_targets.json'),
  );
  if (!fixture.existsSync()) {
    stderr.writeln('Missing snapshot: ${fixture.path}');
    exitCode = 2;
    return;
  }

  final mode = args.contains('--synergy')
      ? ArmorOptimizeRankingMode.synergy
      : ArmorOptimizeRankingMode.standard;

  final doc = jsonDecode(fixture.readAsStringSync()) as Map<String, Object?>;
  final targets = parseCreatorBenchmarkTargets(doc);

  List<CandidatePiece>? inventory;
  ExoticIdentityIndex? exoticIdentity;
  final invPath = Platform.environment['CREATOR_BENCHMARK_INVENTORY'];
  if (invPath != null && invPath.trim().isNotEmpty) {
    final loaded = _loadRealInventory(invPath.trim());
    if (loaded == null) {
      exitCode = 2;
      return;
    }
    inventory = loaded.candidates;
    exoticIdentity = loaded.exoticIdentity;
    // Privacy: never print paths that embed instance ids; aggregates only.
    stdout.writeln(
      'Real inventory mode: ${inventory.length} Warlock candidate pieces',
    );
  }

  final outEnv = Platform.environment['CREATOR_BENCHMARK_OUT'];
  final defaultOut = inventory == null
      ? '${packageRoot.path}/build/benchmark'
      : '/cursor/stores/bot/destiny-private/benchmark-out';
  final outPath = outEnv == null || outEnv.isEmpty ? defaultOut : outEnv;
  if (inventory != null && _isPathInsideRepo(outPath, packageRoot)) {
    stderr.writeln(
      'Refusing in-repo CREATOR_BENCHMARK_OUT while '
      'CREATOR_BENCHMARK_INVENTORY is set: $outPath',
    );
    exitCode = 2;
    return;
  }
  final outDir = Directory(outPath)..createSync(recursive: true);

  final compare = args.contains('--compare-synergy') ||
      args.contains('--off-vs-on') ||
      inventory != null;

  SynergyTagIndex? tagIndex;
  final coveragePath = Platform.environment['CREATOR_BENCHMARK_COVERAGE'] ??
      packageRoot.uri
          .resolve(
            '../../../apps/windows_host/assets/synergy/coverage-table.csv',
          )
          .toFilePath();
  final coverageFile = File(coveragePath);
  if (coverageFile.existsSync()) {
    final coverage = parseSynergyCoverageTable(coverageFile.readAsStringSync());
    if (coverage.isOk) tagIndex = SynergyTagIndex(coverage.table!);
  }

  if (inventory != null) {
    final analysis = analyzeRealInventory(
      targets: targets,
      inventory: inventory,
      exoticIdentity: exoticIdentity,
    );
    final jsonPath = '${outDir.path}/creator_benchmark_real_inventory.json';
    final mdPath = '${outDir.path}/creator_benchmark_real_inventory.md';
    File(jsonPath).writeAsStringSync('${jsonEncode(analysis)}\n');
    File(mdPath).writeAsStringSync(realInventoryReportMarkdown(analysis));
    // Aggregates only — no instance ids / item names from CSV.
    stdout.writeln(const JsonEncoder.withIndent('  ').convert(analysis));
    stdout.writeln('Wrote $jsonPath');
    stdout.writeln('Wrote $mdPath');

    final synergyByTarget = synergyContextsForTargets(
      targets: targets,
      tagIndex: tagIndex,
      inventoryCandidates: inventory,
    );
    final offVsOn = runCreatorBenchmarkOffVsOn(
      targets: targets,
      inventoryCandidates: inventory,
      exoticIdentity: exoticIdentity,
      synergyByTarget: synergyByTarget,
    );
    final cmpJson = '${outDir.path}/synergy-off-vs-on.json';
    final cmpMd = '${outDir.path}/synergy-off-vs-on.md';
    File(cmpJson).writeAsStringSync('${jsonEncode(offVsOn.toJson())}\n');
    File(cmpMd).writeAsStringSync(creatorBenchmarkOffVsOnMarkdown(offVsOn));
    stdout.writeln(creatorBenchmarkOffVsOnMarkdown(offVsOn));
    stdout.writeln('Wrote $cmpJson');
    stdout.writeln('Wrote $cmpMd');

    final partial = runPartialSpecSetMatchBenchmark(
      targets: targets,
      inventoryCandidates: inventory,
      exoticIdentity: exoticIdentity,
      synergyByTarget: synergyByTarget,
    );
    final pJson = '${outDir.path}/synergy-partial-spec.json';
    final pMd = '${outDir.path}/synergy-partial-spec.md';
    File(pJson).writeAsStringSync('${jsonEncode(partial.toPrivateJson())}\n');
    File(pMd).writeAsStringSync(partialSpecOffVsOnMarkdown(partial));
    stdout.writeln(partialSpecOffVsOnMarkdown(partial));
    stdout.writeln('Wrote $pJson');
    stdout.writeln('Wrote $pMd');
    return;
  }

  if (compare) {
    final synergyByTarget = synergyContextsForTargets(
      targets: targets,
      tagIndex: tagIndex,
    );
    final offVsOn = runCreatorBenchmarkOffVsOn(
      targets: targets,
      synergyByTarget: synergyByTarget,
    );
    final cmpJson = '${outDir.path}/synergy-off-vs-on.json';
    final cmpMd = '${outDir.path}/synergy-off-vs-on.md';
    File(cmpJson).writeAsStringSync('${jsonEncode(offVsOn.toJson())}\n');
    File(cmpMd).writeAsStringSync(creatorBenchmarkOffVsOnMarkdown(offVsOn));
    stdout.writeln(creatorBenchmarkOffVsOnMarkdown(offVsOn));
    stdout.writeln('Wrote $cmpJson');
    stdout.writeln('Wrote $cmpMd');

    final partial = runPartialSpecSetMatchBenchmark(
      targets: targets,
      synergyByTarget: synergyByTarget,
    );
    final pJson = '${outDir.path}/synergy-partial-spec.json';
    final pMd = '${outDir.path}/synergy-partial-spec.md';
    // Synthetic / committed: aggregates only (no per-build ids).
    File(pJson).writeAsStringSync('${jsonEncode(partial.toJson())}\n');
    File(pMd).writeAsStringSync(partialSpecOffVsOnMarkdown(partial));
    stdout.writeln(partialSpecOffVsOnMarkdown(partial));
    stdout.writeln('Wrote $pJson');
    stdout.writeln('Wrote $pMd');
    if (!offVsOn.offEqualsPr96Baseline) {
      stderr.writeln('FAIL: off-mode does not match PR 96 baseline shape');
      exitCode = 1;
    }
    return;
  }

  final report = runCreatorBenchmark(
    targets: targets,
    rankingMode: mode,
    inventoryCandidates: null,
  );

  final jsonPath = '${outDir.path}/creator_benchmark_report.json';
  final mdPath = '${outDir.path}/creator_benchmark_report.md';
  File(jsonPath).writeAsStringSync('${jsonEncode(report.toJson())}\n');
  File(mdPath).writeAsStringSync(creatorBenchmarkReportMarkdown(report));

  stdout.writeln(creatorBenchmarkReportMarkdown(report));
  stdout.writeln('Wrote $jsonPath');
  stdout.writeln('Wrote $mdPath');

  if (report.meanScore < report.baselineFloor) {
    stderr.writeln(
      'FAIL: meanScore=${report.meanScore} < floor=${report.baselineFloor}',
    );
    exitCode = 1;
  }
}

class _LoadedInventory {
  const _LoadedInventory({
    required this.candidates,
    required this.exoticIdentity,
  });
  final List<CandidatePiece> candidates;
  final ExoticIdentityIndex exoticIdentity;
}

_LoadedInventory? _loadRealInventory(String path) {
  final file = File(path);
  if (!file.existsSync()) {
    stderr.writeln('CREATOR_BENCHMARK_INVENTORY not found');
    return null;
  }
  final manifest = _loadManifestIdentity();
  final parsed = parseDimArmorCsv(file.readAsStringSync());
  if (!parsed.isOk || parsed.items == null) {
    stderr.writeln('DIM armor CSV parse failed: ${parsed.error}');
    return null;
  }
  final candidates = warlockCandidatesFromDimInventory(
    items: parsed.items!,
    setBonusKeyByItemHash: manifest.setBonusKeyByItemHash,
  );
  return _LoadedInventory(
    candidates: candidates,
    exoticIdentity: manifest.exoticIdentity,
  );
}

class _ManifestIdentity {
  const _ManifestIdentity({
    required this.setBonusKeyByItemHash,
    required this.exoticIdentity,
  });
  final Map<int, String> setBonusKeyByItemHash;
  final ExoticIdentityIndex exoticIdentity;
}

/// Public Manifest sets + items → expanded set map + exotic identity index.
_ManifestIdentity _loadManifestIdentity() {
  final setsPath = Platform.environment['MANIFEST_SET_CACHE'] ??
      '/tmp/bungie-manifest/sets.json';
  final itemsPath = Platform.environment['MANIFEST_ITEMS_CACHE'] ??
      '/tmp/bungie-manifest/items.json';

  final setItems = <int, String>{};
  final setsFile = File(setsPath);
  if (setsFile.existsSync()) {
    final raw = jsonDecode(setsFile.readAsStringSync()) as Map<String, Object?>;
    for (final e in raw.entries) {
      final v = e.value;
      if (v is! Map) continue;
      final name = (v['displayProperties'] is Map)
          ? ((v['displayProperties'] as Map)['name'] as String?)?.trim()
          : null;
      if (name == null || name.isEmpty) continue;
      final items = v['setItems'];
      if (items is! List) continue;
      for (final h in items) {
        final hash = (h as num?)?.toInt();
        if (hash == null) continue;
        setItems.putIfAbsent(hash, () => name);
      }
    }
  } else {
    stderr.writeln('WARN: set cache missing at $setsPath');
  }

  final armorEntries = <(int, String, int)>[];
  final exoticEntries = <(int, String, int)>[];
  final itemsFile = File(itemsPath);
  if (itemsFile.existsSync()) {
    final raw =
        jsonDecode(itemsFile.readAsStringSync()) as Map<String, Object?>;
    for (final e in raw.entries) {
      final v = e.value;
      if (v is! Map) continue;
      final hash = int.tryParse(e.key) ?? (v['hash'] as num?)?.toInt();
      if (hash == null) continue;
      final itemType = (v['itemType'] as num?)?.toInt();
      if (itemType != 2) continue; // armor
      final name = (v['displayProperties'] is Map)
          ? ((v['displayProperties'] as Map)['name'] as String?)?.trim()
          : null;
      if (name == null || name.isEmpty) continue;
      final classType = (v['classType'] as num?)?.toInt() ?? 3;
      armorEntries.add((hash, name, classType));
      final tier = v['inventory'] is Map
          ? ((v['inventory'] as Map)['tierType'] as num?)?.toInt()
          : null;
      final tierName = v['inventory'] is Map
          ? ((v['inventory'] as Map)['tierTypeName'] as String?)
          : null;
      if (tier == 6 || tierName == 'Exotic') {
        exoticEntries.add((hash, name, classType));
      }
    }
  } else {
    stderr.writeln('WARN: items cache missing at $itemsPath');
  }

  return _ManifestIdentity(
    setBonusKeyByItemHash: expandSetBonusKeyByItemHash(
      setItemsHashToSetName: setItems,
      armorItems: armorEntries,
    ),
    exoticIdentity: ExoticIdentityIndex.fromEntries(exoticEntries),
  );
}

/// True when [path] resolves inside the monorepo that contains [packageRoot].
bool _isPathInsideRepo(String path, Directory packageRoot) {
  final repoRoot = packageRoot.uri.resolve('../../..').toFilePath();
  final repo = Directory(repoRoot).resolveSymbolicLinksSync();
  String resolved;
  try {
    resolved = Directory(path).resolveSymbolicLinksSync();
  } catch (_) {
    // Path may not exist yet — resolve parent + basename.
    final abs = File(path).absolute.path;
    resolved = abs;
  }
  final normRepo = repo.endsWith(Platform.pathSeparator)
      ? repo
      : '$repo${Platform.pathSeparator}';
  final normOut = resolved.endsWith(Platform.pathSeparator)
      ? resolved
      : '$resolved${Platform.pathSeparator}';
  return normOut == normRepo || normOut.startsWith(normRepo);
}
