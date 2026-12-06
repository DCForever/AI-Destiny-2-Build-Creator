/// DBD-45 full-corpus synergy coverage benchmarks (private-friendly).
///
/// Runs set-match partial-spec (with before/after exotic+subclass majority),
/// plus weapon / plug hold-outs when a private enrichment file is present.
///
/// Usage (cwd = flutter/packages/domain):
///   CREATOR_BENCHMARK_INVENTORY=/path/to/dim-armor.csv \
///   WEAPON_BENCHMARK_INVENTORY=/path/to/dim-weapons.csv \
///   CREATOR_BENCHMARK_OUT=/cursor/stores/bot/destiny-private/benchmark-out \
///   dart run bin/synergy_coverage_benchmark.dart
library;

import 'dart:convert';
import 'dart:io';

import 'package:destiny2_domain/destiny2_domain.dart';

import 'benchmark_out_guard.dart';

Future<void> main(List<String> args) async {
  final packageRoot = Directory.current;
  final armorPath = Platform.environment['CREATOR_BENCHMARK_INVENTORY'];
  final weaponInvPath = Platform.environment['WEAPON_BENCHMARK_INVENTORY'];
  final armorInventorySet =
      armorPath != null && armorPath.trim().isNotEmpty;
  final weaponInventorySet =
      weaponInvPath != null && weaponInvPath.trim().isNotEmpty;
  // Either armor or weapon DIM CSV counts as inventory mode (private out).
  final inventorySet = armorInventorySet || weaponInventorySet;
  final outEnv = Platform.environment['CREATOR_BENCHMARK_OUT'];
  final defaultOut = inventorySet
      ? '/cursor/stores/bot/destiny-private/benchmark-out'
      : '${packageRoot.path}/build/benchmark';
  final outPath = outEnv == null || outEnv.isEmpty ? defaultOut : outEnv;
  try {
    assertSafeBenchmarkOutPath(
      outPath: outPath,
      packageRoot: packageRoot,
      inventorySet: inventorySet,
      envName: 'CREATOR_BENCHMARK_OUT',
    );
  } on BenchmarkOutGuardException catch (e) {
    stderr.writeln('$e');
    exitCode = 2;
    return;
  }
  final outDir = Directory(outPath)..createSync(recursive: true);

  final fixture = File.fromUri(
    packageRoot.uri.resolve('test/fixtures/benchmark/creator_targets.json'),
  );
  final doc = jsonDecode(fixture.readAsStringSync()) as Map<String, Object?>;
  final targets = parseCreatorBenchmarkTargets(doc);

  List<CandidatePiece>? armorInventory;
  ExoticIdentityIndex? exoticIdentity;
  if (armorInventorySet) {
    final loaded = _loadArmor(armorPath!.trim());
    if (loaded != null) {
      armorInventory = loaded.candidates;
      exoticIdentity = loaded.exoticIdentity;
      stdout.writeln(
        'Armor inventory: ${armorInventory.length} Warlock candidates',
      );
    }
  }

  SynergyTagIndex? tagIndex;
  final coveragePath = packageRoot.uri
      .resolve(
        '../../../apps/windows_host/assets/synergy/coverage-table.csv',
      )
      .toFilePath();
  final coverageFile = File(coveragePath);
  if (coverageFile.existsSync()) {
    final coverage = parseSynergyCoverageTable(coverageFile.readAsStringSync());
    if (coverage.isOk) tagIndex = SynergyTagIndex(coverage.table!);
  }
  final synergyByTarget = synergyContextsForTargets(
    targets: targets,
    tagIndex: tagIndex,
    inventoryCandidates: armorInventory,
  );

  final partial = runPartialSpecSetMatchBenchmark(
    targets: targets,
    inventoryCandidates: armorInventory,
    exoticIdentity: exoticIdentity,
    synergyByTarget: synergyByTarget,
  );
  File('${outDir.path}/synergy-partial-spec.json')
      .writeAsStringSync('${jsonEncode(partial.toPrivateJson())}\n');
  File('${outDir.path}/synergy-partial-spec.md')
      .writeAsStringSync(partialSpecOffVsOnMarkdown(partial));
  stdout.writeln(partialSpecOffVsOnMarkdown(partial));

  final enrichPath = Platform.environment['CREATOR_ENRICHMENT'] ??
      '${outDir.path}/creator_loadout_enrichment.json';
  final enrichFile = File(enrichPath);
  if (!enrichFile.existsSync()) {
    stdout.writeln(
      'No enrichment at $enrichPath — weapon/plug hold-outs skipped '
      '(creator_targets.json has no weapon/plug fields).',
    );
    _writeScorableSummary(
      outDir,
      weaponsScorable: 0,
      plugsScorable: 0,
      total: targets.length,
    );
    return;
  }

  final enrich = jsonDecode(enrichFile.readAsStringSync()) as Map;
  final byDimId = enrich['byDimId'] as Map? ?? {};
  stdout.writeln(
    'Enrichment loaded: ${byDimId.length} dimIds '
    '(summary counts: ${jsonEncode(enrich['counts'])})',
  );

  final weaponCorpus = <WeaponPeerCorpusEntry>[];
  final plugCorpus = <PlugPeerCorpusEntry>[];
  for (final t in targets) {
    final row = byDimId[t.dimId];
    if (row is! Map) continue;
    final subclass = subclassKeyFromCreatorPath(t.path) ?? '';
    final exotic = t.exoticArmorName ?? '';
    final weapons = _stringList(row['weaponNames']);
    final aspects = _stringList(row['aspectNames']);
    final fragments = _stringList(row['fragmentNames']);
    final mods = _stringList(row['modNames']);
    final note = row['note']?.toString();
    if (weapons.isNotEmpty && exotic.isNotEmpty && subclass.isNotEmpty) {
      weaponCorpus.add(
        WeaponPeerCorpusEntry(
          id: t.dimId,
          exoticName: exotic,
          subclassKey: subclass,
          name: t.name,
          note: note,
          usesWeaponNames: weapons,
        ),
      );
    }
    if ((aspects.isNotEmpty || fragments.isNotEmpty || mods.isNotEmpty) &&
        exotic.isNotEmpty &&
        subclass.isNotEmpty) {
      plugCorpus.add(
        PlugPeerCorpusEntry(
          id: t.dimId,
          exoticName: exotic,
          subclassKey: subclass,
          name: t.name,
          note: note,
          aspectNames: aspects,
          fragmentNames: fragments,
          modNames: mods,
        ),
      );
    }
  }

  List<FillInInventoryItem> weaponInventory = const [];
  if (weaponInventorySet) {
    final parsed =
        parseDimWeaponsCsv(File(weaponInvPath!.trim()).readAsStringSync());
    if (parsed.isOk && parsed.items != null) {
      weaponInventory = [
        for (final i in parsed.items!)
          if (!i.isExotic &&
              (i.slot == EquipmentSlot.primary ||
                  i.slot == EquipmentSlot.special ||
                  i.slot == EquipmentSlot.heavy) &&
              i.instanceId.trim().isNotEmpty)
            i,
      ];
      stdout.writeln('Weapon inventory: ${weaponInventory.length} instances');
    }
  }

  WeaponRecommendOffVsOn? weaponCmp;
  if (weaponCorpus.isNotEmpty && weaponInventory.isNotEmpty) {
    weaponCmp = runWeaponRecommendHoldOut(
      corpus: weaponCorpus,
      inventory: weaponInventory,
    );
    File('${outDir.path}/synergy-weapon-recommend.json')
        .writeAsStringSync('${jsonEncode(weaponCmp.toJson())}\n');
    File('${outDir.path}/synergy-weapon-recommend.md')
        .writeAsStringSync(weaponRecommendOffVsOnMarkdown(weaponCmp));
    stdout.writeln(weaponRecommendOffVsOnMarkdown(weaponCmp));
  } else {
    stdout.writeln(
      'Weapon hold-out not scored: corpus=${weaponCorpus.length}, '
      'inventory=${weaponInventory.length}',
    );
  }

  PlugRecommendOffVsOn? plugCmp;
  if (plugCorpus.isNotEmpty) {
    plugCmp = runPlugRecommendHoldOut(corpus: plugCorpus);
    File('${outDir.path}/synergy-plug-recommend.json')
        .writeAsStringSync('${jsonEncode(plugCmp.toJson())}\n');
    File('${outDir.path}/synergy-plug-recommend.md')
        .writeAsStringSync(plugRecommendOffVsOnMarkdown(plugCmp));
    stdout.writeln(plugRecommendOffVsOnMarkdown(plugCmp));
  } else {
    stdout.writeln('Plug hold-out not scored: corpus=${plugCorpus.length}');
  }

  _writeScorableSummary(
    outDir,
    weaponsScorable: weaponCmp?.scored ?? 0,
    plugsScorable: plugCmp?.scored ?? 0,
    total: targets.length,
    weaponCorpus: weaponCorpus.length,
    plugCorpus: plugCorpus.length,
  );
}

void _writeScorableSummary(
  Directory outDir, {
  required int weaponsScorable,
  required int plugsScorable,
  required int total,
  int weaponCorpus = 0,
  int plugCorpus = 0,
}) {
  final summary = {
    'totalCreatorTargets': total,
    'weaponPeerCorpusRows': weaponCorpus,
    'weaponHoldOutScored': weaponsScorable,
    'plugPeerCorpusRows': plugCorpus,
    'plugHoldOutScored': plugsScorable,
  };
  File('${outDir.path}/synergy-coverage-scorable.json')
      .writeAsStringSync('${jsonEncode(summary)}\n');
  stdout.writeln('Scorable summary: ${jsonEncode(summary)}');
}

List<String> _stringList(Object? v) => [
      if (v is List)
        for (final n in v)
          if (n.toString().trim().isNotEmpty) n.toString().trim(),
    ];

class _LoadedArmor {
  const _LoadedArmor({required this.candidates, required this.exoticIdentity});
  final List<CandidatePiece> candidates;
  final ExoticIdentityIndex exoticIdentity;
}

_LoadedArmor? _loadArmor(String path) {
  final file = File(path);
  if (!file.existsSync()) {
    stderr.writeln('Armor inventory missing: $path');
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
  return _LoadedArmor(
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
      if (itemType != 2) continue;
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
  }

  return _ManifestIdentity(
    setBonusKeyByItemHash: expandSetBonusKeyByItemHash(
      setItemsHashToSetName: setItems,
      armorItems: armorEntries,
    ),
    exoticIdentity: ExoticIdentityIndex.fromEntries(exoticEntries),
  );
}
