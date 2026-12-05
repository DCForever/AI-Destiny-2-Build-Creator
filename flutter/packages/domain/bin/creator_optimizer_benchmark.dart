/// Runnable creator-loadout optimizer benchmark (DBD-35).
///
/// Offline only — reads the checked-in snapshot and writes JSON + Markdown
/// reports. Never fetches dim.gg or Bungie.
///
/// Usage (cwd = flutter/packages/domain):
///   dart run bin/creator_optimizer_benchmark.dart
///   CREATOR_BENCHMARK_OUT=/tmp/bench dart run bin/creator_optimizer_benchmark.dart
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
    stderr.writeln(
      'Generate once with: node scripts/benchmark/snapshot-creator-targets.mjs',
    );
    exitCode = 2;
    return;
  }

  final mode = args.contains('--synergy')
      ? ArmorOptimizeRankingMode.synergy
      : ArmorOptimizeRankingMode.standard;

  final doc = jsonDecode(fixture.readAsStringSync()) as Map<String, Object?>;
  final targets = parseCreatorBenchmarkTargets(doc);
  final report = runCreatorBenchmark(targets: targets, rankingMode: mode);

  final outEnv = Platform.environment['CREATOR_BENCHMARK_OUT'];
  final outDir = Directory(
    outEnv == null || outEnv.isEmpty
        ? '${packageRoot.path}/build/benchmark'
        : outEnv,
  )..createSync(recursive: true);

  final jsonPath = '${outDir.path}/creator_benchmark_report.json';
  final mdPath = '${outDir.path}/creator_benchmark_report.md';
  File(jsonPath).writeAsStringSync('${jsonEncode(report.toJson())}\n');
  File(mdPath).writeAsStringSync(creatorBenchmarkReportMarkdown(report));

  stdout.writeln(creatorBenchmarkReportMarkdown(report));
  stdout.writeln('Wrote $jsonPath');
  stdout.writeln('Wrote $mdPath');

  if (report.passRate < report.baselineFloor) {
    stderr.writeln(
      'FAIL: passRate=${report.passRate} < floor=${report.baselineFloor}',
    );
    exitCode = 1;
  }
}
