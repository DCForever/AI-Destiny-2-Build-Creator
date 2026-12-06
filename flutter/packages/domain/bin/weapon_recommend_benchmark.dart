/// Hold-out weapon recommend benchmark (DBD-43).
///
/// Synthetic (committed aggregates) or real inventory (private out dir).
/// Never commits inventory CSV or instance ids.
///
/// Usage (cwd = flutter/packages/domain):
///   dart run bin/weapon_recommend_benchmark.dart
///   WEAPON_BENCHMARK_INVENTORY=/path/to/dim-weapons.csv \
///     WEAPON_BENCHMARK_MATRIX=../../../apps/windows_host/assets/pilot/contrast_matrix.json \
///     WEAPON_BENCHMARK_OUT=/cursor/stores/bot/destiny-private/benchmark-out \
///     dart run bin/weapon_recommend_benchmark.dart
library;

import 'dart:convert';
import 'dart:io';

import 'package:destiny2_domain/destiny2_domain.dart';

import 'benchmark_out_guard.dart';

Future<void> main(List<String> args) async {
  final packageRoot = Directory.current;
  final outEnv = Platform.environment['WEAPON_BENCHMARK_OUT'];
  final invPath = Platform.environment['WEAPON_BENCHMARK_INVENTORY'];
  final matrixEnv = Platform.environment['WEAPON_BENCHMARK_MATRIX'];
  final inventorySet = invPath != null && invPath.trim().isNotEmpty;

  final defaultOut = !inventorySet
      ? '${packageRoot.path}/build/benchmark'
      : '/cursor/stores/bot/destiny-private/benchmark-out';
  final outPath = outEnv == null || outEnv.isEmpty ? defaultOut : outEnv;
  try {
    assertSafeBenchmarkOutPath(
      outPath: outPath,
      packageRoot: packageRoot,
      inventorySet: inventorySet,
      envName: 'WEAPON_BENCHMARK_OUT',
    );
  } on BenchmarkOutGuardException catch (e) {
    stderr.writeln('$e');
    exitCode = 2;
    return;
  }
  final outDir = Directory(outPath)..createSync(recursive: true);

  final corpus = _loadCorpus(
    packageRoot: packageRoot,
    matrixEnv: matrixEnv,
  );
  if (corpus.isEmpty) {
    stderr.writeln('No weapon peer corpus loaded');
    exitCode = 2;
    return;
  }
  stdout.writeln('Corpus rows: ${corpus.length}');

  List<FillInInventoryItem> inventory;
  if (invPath != null && invPath.trim().isNotEmpty) {
    final loaded = _loadWeaponsInventory(invPath.trim());
    if (loaded == null) {
      exitCode = 2;
      return;
    }
    inventory = loaded;
    stdout.writeln(
      'Real inventory mode: ${inventory.length} weapon instances '
      '(aggregates only)',
    );
  } else {
    inventory = _syntheticInventoryFromCorpus(corpus);
  }

  final cmp = runWeaponRecommendHoldOut(
    corpus: corpus,
    inventory: inventory,
  );
  final md = weaponRecommendOffVsOnMarkdown(cmp);
  final jsonPath = '${outDir.path}/synergy-weapon-recommend.json';
  final mdPath = '${outDir.path}/synergy-weapon-recommend.md';
  File(jsonPath).writeAsStringSync('${jsonEncode(cmp.toJson())}\n');
  File(mdPath).writeAsStringSync(md);
  stdout.writeln(md);
  stdout.writeln('Wrote $jsonPath');
  stdout.writeln('Wrote $mdPath');

  final withKeyword = _peerCoverage(corpus, requireKeyword: true);
  final withoutKeyword = _peerCoverage(corpus, requireKeyword: false);
  stdout.writeln(
    'Peer corpus coverage (has Uses + exotic+subclass peer):\n'
    '  keyword-gated: ${(withKeyword * 100).toStringAsFixed(1)}%\n'
    '  exotic+subclass fallback: ${(withoutKeyword * 100).toStringAsFixed(1)}%\n'
    '  (Part A set-derive was 43.11% keyword/reason rules only; '
    'a cheap exotic+subclass majority rule would raise set-derive similarly '
    'without changing PR 104.)',
  );
}

List<WeaponPeerCorpusEntry> _loadCorpus({
  required Directory packageRoot,
  required String? matrixEnv,
}) {
  final paths = <String>[
    if (matrixEnv != null && matrixEnv.trim().isNotEmpty) matrixEnv.trim(),
    packageRoot.uri
        .resolve('test/fixtures/benchmark/weapon_peer_corpus.json')
        .toFilePath(),
    // cwd = flutter/packages/domain → ../../apps/windows_host/...
    packageRoot.uri
        .resolve('../../apps/windows_host/assets/pilot/contrast_matrix.json')
        .toFilePath(),
    packageRoot.uri
        .resolve('test/fixtures/warlock_matrix_min.json')
        .toFilePath(),
  ];
  for (final path in paths) {
    final file = File(path);
    if (!file.existsSync()) continue;
    final fromFixture = _corpusFromWeaponFixture(file);
    if (fromFixture.isNotEmpty) return fromFixture;
    final fromPilot = _corpusFromContrastPilot(file);
    if (fromPilot.isNotEmpty) return fromPilot;
    try {
      final decoded = jsonDecode(file.readAsStringSync());
      final rows = parseWarlockMatrix(decoded);
      if (rows.isEmpty) continue;
      return [
        for (var i = 0; i < rows.length; i++)
          weaponPeerFromWarlockMatrix(rows[i], id: 'matrix_$i'),
      ];
    } catch (_) {
      // try next path
    }
  }
  return const [];
}

List<WeaponPeerCorpusEntry> _corpusFromWeaponFixture(File file) {
  final decoded = jsonDecode(file.readAsStringSync());
  if (decoded is! Map) return const [];
  final builds = decoded['builds'];
  if (builds is! List) return const [];
  final out = <WeaponPeerCorpusEntry>[];
  for (final raw in builds) {
    if (raw is! Map) continue;
    final id = raw['id']?.toString();
    final exotic = raw['exoticName']?.toString();
    final subclass = raw['subclassKey']?.toString();
    if (id == null || exotic == null || subclass == null) continue;
    final note = raw['note']?.toString();
    final listed = raw['usesWeaponNames'];
    final uses = <String>{
      if (listed is List)
        for (final n in listed)
          if (n.toString().trim().isNotEmpty) n.toString().trim(),
      ...parseWeaponUsesFromNotes(note),
    };
    out.add(
      WeaponPeerCorpusEntry(
        id: id,
        exoticName: exotic,
        subclassKey: subclass,
        name: raw['name']?.toString(),
        note: note,
        usesWeaponNames: uses.toList(growable: false),
      ),
    );
  }
  return out;
}

List<WeaponPeerCorpusEntry> _corpusFromContrastPilot(File file) {
  final decoded = jsonDecode(file.readAsStringSync());
  if (decoded is! Map) return const [];
  final out = <WeaponPeerCorpusEntry>[];
  var i = 0;

  void addBuild({
    required String exotic,
    required String subclass,
    required Map build,
  }) {
    final note = build['dim_notes']?.toString() ?? build['note']?.toString();
    final name = build['name']?.toString();
    final loop = build['loop']?.toString();
    final does = build['does']?.toString();
    final uses = <String>{
      ...parseWeaponUsesFromNotes(note),
      ...parseWeaponUsesFromNotes(loop),
      ...parseWeaponUsesFromNotes(does),
    };
    out.add(
      WeaponPeerCorpusEntry(
        id: 'contrast_${i++}',
        exoticName: exotic,
        subclassKey: subclass,
        name: name,
        loop: loop,
        does: does,
        note: note,
        usesWeaponNames: uses.toList(growable: false),
      ),
    );
  }

  final exotics = decoded['exotics'];
  if (exotics is Map) {
    for (final exoticEntry in exotics.entries) {
      final exotic = exoticEntry.key.toString();
      final bySubclass = exoticEntry.value;
      if (bySubclass is! Map) continue;
      for (final subEntry in bySubclass.entries) {
        final subclass = subEntry.key.toString();
        final bucket = subEntry.value;
        if (bucket is Map) {
          final builds = bucket['builds'];
          if (builds is List) {
            for (final b in builds) {
              if (b is Map) {
                addBuild(exotic: exotic, subclass: subclass, build: b);
              }
            }
          }
        }
      }
    }
  }
  return out;
}

WeaponPeerCorpusEntry weaponPeerFromWarlockMatrix(
  WarlockMatrixBuild row, {
  required String id,
}) {
  final uses = <String>{
    ...parseWeaponUsesFromNotes(row.note),
    ...parseWeaponUsesFromNotes(row.loop),
    ...parseWeaponUsesFromNotes(row.does),
  };
  return WeaponPeerCorpusEntry(
    id: id,
    exoticName: row.exoticName,
    subclassKey: row.subclassKey,
    name: row.name,
    loop: row.loop,
    does: row.does,
    note: row.note,
    usesWeaponNames: uses.toList(growable: false),
  );
}

List<FillInInventoryItem>? _loadWeaponsInventory(String path) {
  final file = File(path);
  if (!file.existsSync()) {
    stderr.writeln('Inventory file missing');
    return null;
  }
  final parsed = parseDimWeaponsCsv(file.readAsStringSync());
  if (!parsed.isOk || parsed.items == null) {
    stderr.writeln('Could not parse weapons CSV: ${parsed.error}');
    return null;
  }
  return [
    for (final i in parsed.items!)
      if (!i.isExotic &&
          (i.slot == EquipmentSlot.primary ||
              i.slot == EquipmentSlot.special ||
              i.slot == EquipmentSlot.heavy) &&
          i.instanceId.trim().isNotEmpty)
        i,
  ];
}

List<FillInInventoryItem> _syntheticInventoryFromCorpus(
  List<WeaponPeerCorpusEntry> corpus,
) {
  final names = <String>{};
  for (final row in corpus) {
    for (final n in row.usesWeaponNames) {
      if (n.trim().isNotEmpty) names.add(n.trim());
    }
  }
  // One owned copy per combat slot so slot filters do not hide peer names.
  final slots = [
    EquipmentSlot.primary,
    EquipmentSlot.special,
    EquipmentSlot.heavy,
  ];
  final out = <FillInInventoryItem>[];
  var i = 0;
  for (final name in names) {
    for (final slot in slots) {
      out.add(
        FillInInventoryItem(
          instanceId: 'syn_$i',
          itemHash: 1000 + i,
          slot: slot,
          name: name,
          isExotic: false,
          damageType: i % 2 == 0 ? 'Solar' : 'Void',
          weaponType: 'Auto Rifle',
        ),
      );
      i += 1;
    }
  }
  return out;
}

double _peerCoverage(
  List<WeaponPeerCorpusEntry> corpus, {
  required bool requireKeyword,
}) {
  if (corpus.isEmpty) return 0;
  var hits = 0;
  for (final target in corpus) {
    if (target.usesWeaponNames.isEmpty) continue;
    final keyword = keywordFromCreatorName(target.name ?? target.id);
    final peers = [
      for (final row in corpus)
        if (row.id != target.id &&
            row.exoticName.trim().toLowerCase() ==
                target.exoticName.trim().toLowerCase() &&
            row.subclassKey.trim().toLowerCase() ==
                target.subclassKey.trim().toLowerCase())
          row,
    ];
    final keyed = requireKeyword && keyword.isNotEmpty
        ? [
            for (final row in peers)
              if ((row.name ?? '').toLowerCase().contains(keyword) ||
                  (row.note ?? '').toLowerCase().contains(keyword) ||
                  (row.loop ?? '').toLowerCase().contains(keyword) ||
                  (row.does ?? '').toLowerCase().contains(keyword))
                row,
          ]
        : peers;
    final pool = keyed.isNotEmpty
        ? keyed
        : (requireKeyword ? <WeaponPeerCorpusEntry>[] : peers);
    final hasUses = pool.any((p) => p.usesWeaponNames.isNotEmpty);
    if (hasUses) hits += 1;
  }
  return hits / corpus.length;
}
