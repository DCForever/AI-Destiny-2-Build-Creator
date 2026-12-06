/// Hold-out plug recommend benchmark (DBD-44).
///
/// Usage (cwd = flutter/packages/domain):
///   dart run bin/plug_recommend_benchmark.dart
library;

import 'dart:convert';
import 'dart:io';

import 'package:destiny2_domain/destiny2_domain.dart';

import 'benchmark_out_guard.dart';

Future<void> main(List<String> args) async {
  final packageRoot = Directory.current;
  final outEnv = Platform.environment['PLUG_BENCHMARK_OUT'];
  final outPath = outEnv == null || outEnv.isEmpty
      ? '${packageRoot.path}/build/benchmark'
      : outEnv;
  try {
    assertSafeBenchmarkOutPath(
      outPath: outPath,
      packageRoot: packageRoot,
      inventorySet: false,
      envName: 'PLUG_BENCHMARK_OUT',
    );
  } on BenchmarkOutGuardException catch (e) {
    stderr.writeln('$e');
    exitCode = 2;
    return;
  }
  final outDir = Directory(outPath)..createSync(recursive: true);

  final fixture = File(
    packageRoot.uri
        .resolve('test/fixtures/benchmark/plug_peer_corpus.json')
        .toFilePath(),
  );
  if (!fixture.existsSync()) {
    stderr.writeln('Missing ${fixture.path}');
    exitCode = 2;
    return;
  }

  final corpus = _load(fixture);
  final cmp = runPlugRecommendHoldOut(corpus: corpus);
  final md = plugRecommendOffVsOnMarkdown(cmp);
  final jsonPath = '${outDir.path}/synergy-plug-recommend.json';
  final mdPath = '${outDir.path}/synergy-plug-recommend.md';
  File(jsonPath).writeAsStringSync('${jsonEncode(cmp.toJson())}\n');
  File(mdPath).writeAsStringSync(md);
  stdout.writeln(md);
  stdout.writeln('Wrote $jsonPath');
  stdout.writeln('Wrote $mdPath');
}

List<PlugPeerCorpusEntry> _load(File file) {
  final decoded = jsonDecode(file.readAsStringSync());
  if (decoded is! Map) return const [];
  final builds = decoded['builds'];
  if (builds is! List) return const [];
  final out = <PlugPeerCorpusEntry>[];
  for (final raw in builds) {
    if (raw is! Map) continue;
    final id = raw['id']?.toString();
    final exotic = raw['exoticName']?.toString();
    final subclass = raw['subclassKey']?.toString();
    if (id == null || exotic == null || subclass == null) continue;
    List<String> names(Object? v) => [
          if (v is List)
            for (final n in v)
              if (n.toString().trim().isNotEmpty) n.toString().trim(),
        ];
    out.add(
      PlugPeerCorpusEntry(
        id: id,
        exoticName: exotic,
        subclassKey: subclass,
        name: raw['name']?.toString(),
        note: raw['note']?.toString(),
        aspectNames: names(raw['aspectNames']),
        fragmentNames: names(raw['fragmentNames']),
        modNames: names(raw['modNames']),
      ),
    );
  }
  return out;
}
