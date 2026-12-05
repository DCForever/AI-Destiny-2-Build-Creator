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
  final invPath = Platform.environment['CREATOR_BENCHMARK_INVENTORY'];
  if (invPath != null && invPath.trim().isNotEmpty) {
    inventory = _loadRealInventory(invPath.trim());
    if (inventory == null) {
      exitCode = 2;
      return;
    }
    // Privacy: never print paths that embed instance ids; aggregates only.
    stdout.writeln(
      'Real inventory mode: ${inventory.length} Warlock candidate pieces',
    );
  }

  final outEnv = Platform.environment['CREATOR_BENCHMARK_OUT'];
  final defaultOut = inventory == null
      ? '${packageRoot.path}/build/benchmark'
      : '/cursor/stores/bot/destiny-private/benchmark-out';
  final outDir = Directory(
    outEnv == null || outEnv.isEmpty ? defaultOut : outEnv,
  )..createSync(recursive: true);

  if (inventory != null) {
    final analysis = analyzeRealInventory(
      targets: targets,
      inventory: inventory,
    );
    final jsonPath = '${outDir.path}/creator_benchmark_real_inventory.json';
    final mdPath = '${outDir.path}/creator_benchmark_real_inventory.md';
    File(jsonPath).writeAsStringSync('${jsonEncode(analysis)}\n');
    File(mdPath).writeAsStringSync(realInventoryReportMarkdown(analysis));
    // Aggregates only — no instance ids / item names from CSV.
    stdout.writeln(const JsonEncoder.withIndent('  ').convert(analysis));
    stdout.writeln('Wrote $jsonPath');
    stdout.writeln('Wrote $mdPath');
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

List<CandidatePiece>? _loadRealInventory(String path) {
  final file = File(path);
  if (!file.existsSync()) {
    stderr.writeln('CREATOR_BENCHMARK_INVENTORY not found');
    return null;
  }
  final setMap = _loadSetBonusKeyByItemHash();
  // Set family strings come from setBonusKeyByItemHash at candidate map time;
  // CSV parse only needs stats/class/slot (armorSetHash optional).
  final parsed = parseDimArmorCsv(file.readAsStringSync());
  if (!parsed.isOk || parsed.items == null) {
    stderr.writeln('DIM armor CSV parse failed: ${parsed.error}');
    return null;
  }
  return warlockCandidatesFromDimInventory(
    items: parsed.items!,
    setBonusKeyByItemHash: setMap,
  );
}

/// Load itemHash → set family display name from a public Manifest sets JSON.
Map<int, String> _loadSetBonusKeyByItemHash() {
  final cache = Platform.environment['MANIFEST_SET_CACHE'] ??
      '/tmp/bungie-manifest/sets.json';
  final file = File(cache);
  if (!file.existsSync()) {
    stderr.writeln(
      'WARN: set cache missing at $cache — legendary set keys unset',
    );
    return const {};
  }
  final raw = jsonDecode(file.readAsStringSync()) as Map<String, Object?>;
  final out = <int, String>{};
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
      out.putIfAbsent(hash, () => name);
    }
  }
  return out;
}
