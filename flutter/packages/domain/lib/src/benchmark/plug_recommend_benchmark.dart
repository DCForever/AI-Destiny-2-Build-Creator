/// Hold-out plug recommendation benchmark (DBD-44).
///
/// For each peer with known aspects/fragments/mods: exclude self, recommend
/// OFF (keyword-only candidates, empty peer corpus) vs ON (peers + keyword),
/// measure share of creator plug names that appear in top picks.
library;

import '../fill_in/recommend_plugs_from_spec.dart';
import 'creator_benchmark_partial_spec.dart' show keywordFromCreatorName;

/// Aggregate off vs on for plug top-N hit rate.
class PlugRecommendOffVsOn {
  const PlugRecommendOffVsOn({
    required this.total,
    required this.scored,
    required this.offHitRate,
    required this.onHitRate,
    required this.deltaHitRate,
    required this.oracleNameCount,
  });

  final int total;
  final int scored;
  final double offHitRate;
  final double onHitRate;
  final double deltaHitRate;
  final int oracleNameCount;

  Map<String, Object?> toJson() => {
        'total': total,
        'scored': scored,
        'offHitRate': offHitRate,
        'onHitRate': onHitRate,
        'deltaHitRate': deltaHitRate,
        'oracleNameCount': oracleNameCount,
      };
}

double _hitRate({
  required List<String> oracleNames,
  required PlugRecommendResult rec,
}) {
  if (oracleNames.isEmpty) return 0.0;
  final recommended = <String>{
    for (final kind in rec.byKind)
      for (final p in kind.picks) p.name.trim().toLowerCase(),
  };
  var hits = 0;
  for (final n in oracleNames) {
    if (recommended.contains(n.trim().toLowerCase())) hits += 1;
  }
  return hits / oracleNames.length;
}

List<PlugCandidate> _candidatesFromCorpus(List<PlugPeerCorpusEntry> corpus) {
  final seen = <String>{};
  final out = <PlugCandidate>[];
  void add(String name, PlugRecommendKind kind) {
    final key = '${kind.name}:${name.trim().toLowerCase()}';
    if (name.trim().isEmpty || !seen.add(key)) return;
    out.add(PlugCandidate(name: name.trim(), kind: kind));
  }

  for (final row in corpus) {
    for (final n in row.aspectNames) {
      add(n, PlugRecommendKind.aspect);
    }
    for (final n in row.fragmentNames) {
      add(n, PlugRecommendKind.fragment);
    }
    for (final n in row.modNames) {
      add(n, PlugRecommendKind.armorMod);
    }
  }
  return out;
}

/// Hold-out benchmark across aspect + fragment + armorMod kinds.
PlugRecommendOffVsOn runPlugRecommendHoldOut({
  required List<PlugPeerCorpusEntry> corpus,
  List<PlugCandidate>? candidates,
}) {
  final pool = candidates ?? _candidatesFromCorpus(corpus);
  var scored = 0;
  var offHits = 0.0;
  var onHits = 0.0;
  var oracleNames = 0;

  for (final target in corpus) {
    final oracle = <String>[
      ...target.aspectNames,
      ...target.fragmentNames,
      ...target.modNames,
    ].where((n) => n.trim().isNotEmpty).toList();
    if (oracle.isEmpty) continue;

    final keyword = keywordFromCreatorName(target.name ?? target.id);
    const kinds = {
      PlugRecommendKind.aspect,
      PlugRecommendKind.fragment,
      PlugRecommendKind.armorMod,
    };

    final off = recommendPlugsFromSpec(
      exoticName: target.exoticName,
      subclassKey: target.subclassKey,
      keyword: keyword,
      corpus: const [],
      candidates: pool,
      emptyKinds: kinds,
      excludeIds: {target.id},
    );
    final on = recommendPlugsFromSpec(
      exoticName: target.exoticName,
      subclassKey: target.subclassKey,
      keyword: keyword,
      corpus: corpus,
      candidates: pool,
      emptyKinds: kinds,
      excludeIds: {target.id},
    );

    scored += 1;
    offHits += _hitRate(oracleNames: oracle, rec: off);
    onHits += _hitRate(oracleNames: oracle, rec: on);
    oracleNames += oracle.length;
  }

  final offRate = scored == 0 ? 0.0 : offHits / scored;
  final onRate = scored == 0 ? 0.0 : onHits / scored;
  return PlugRecommendOffVsOn(
    total: corpus.length,
    scored: scored,
    offHitRate: offRate,
    onHitRate: onRate,
    deltaHitRate: onRate - offRate,
    oracleNameCount: oracleNames,
  );
}

String plugRecommendOffVsOnMarkdown(PlugRecommendOffVsOn cmp) {
  final buf = StringBuffer();
  buf.writeln('# Plug recommend — partial-spec hold-out (aspects/fragments/mods)');
  buf.writeln();
  buf.writeln('| Metric | Off | On | Delta |');
  buf.writeln('| --- | ---: | ---: | ---: |');
  buf.writeln(
    '| Top-N hit rate (creator plug names) | ${_pct(cmp.offHitRate)} | '
    '${_pct(cmp.onHitRate)} | ${_pctDelta(cmp.deltaHitRate)} |',
  );
  buf.writeln();
  buf.writeln('- Scored builds: ${cmp.scored} / ${cmp.total}');
  buf.writeln('- Oracle plug names: ${cmp.oracleNameCount}');
  return buf.toString();
}

String _pct(double v) => '${(v * 100).toStringAsFixed(2)}%';
String _pctDelta(double v) {
  final sign = v > 0 ? '+' : '';
  return '$sign${(v * 100).toStringAsFixed(2)} pp';
}
