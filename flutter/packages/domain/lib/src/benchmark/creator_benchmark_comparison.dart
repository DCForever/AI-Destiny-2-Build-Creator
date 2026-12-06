/// Off-vs-on synergy ranking comparison for the creator benchmark (DBD-42).
library;

import '../evaluators/optimizer_synergy.dart';
import '../models/optimizer.dart';
import '../synergy_profile/synergy_profile.dart';
import '../synergy_profile/synergy_tag_index.dart';
import 'creator_benchmark.dart';
import 'creator_benchmark_pool.dart';
import 'creator_benchmark_types.dart';

/// Aggregate metrics for one ranking mode.
class CreatorBenchmarkModeMetrics {
  const CreatorBenchmarkModeMetrics({
    required this.rankingMode,
    required this.top1Rate,
    required this.top5Rate,
    required this.meanGradedCloseness,
    required this.meanOracleRank,
    required this.total,
  });

  final ArmorOptimizeRankingMode rankingMode;
  final double top1Rate;
  final double top5Rate;
  final double meanGradedCloseness;
  final double? meanOracleRank;
  final int total;

  factory CreatorBenchmarkModeMetrics.fromReport(CreatorBenchmarkReport report) {
    final scored = [
      for (final s in report.scores)
        if (!s.notes.contains('oracle_skipped')) s,
    ];
    final top5 = scored
        .where((s) => s.oracleRank != null && s.oracleRank! <= 5)
        .length;
    return CreatorBenchmarkModeMetrics(
      rankingMode: report.rankingMode,
      top1Rate: report.top1MatchRate,
      top5Rate: scored.isEmpty ? 0.0 : top5 / scored.length,
      meanGradedCloseness: report.meanScore,
      meanOracleRank: report.meanOracleRank,
      total: report.total,
    );
  }

  Map<String, Object?> toJson() => {
        'rankingMode': rankingMode.name,
        'top1Rate': top1Rate,
        'top5Rate': top5Rate,
        'meanGradedCloseness': meanGradedCloseness,
        'meanOracleRank': meanOracleRank,
        'total': total,
      };
}

/// Side-by-side off vs on comparison (+ deltas).
class CreatorBenchmarkOffVsOn {
  const CreatorBenchmarkOffVsOn({
    required this.off,
    required this.on,
    required this.deltaTop1Rate,
    required this.deltaTop5Rate,
    required this.deltaMeanGradedCloseness,
    required this.deltaMeanOracleRank,
    required this.offEqualsPr96Baseline,
    this.offSetMatchTop1Rate,
    this.onSetMatchTop1Rate,
    this.deltaSetMatchTop1Rate,
    this.poolKind = 'synthetic',
  });

  final CreatorBenchmarkModeMetrics off;
  final CreatorBenchmarkModeMetrics on;
  final double deltaTop1Rate;
  final double deltaTop5Rate;
  final double deltaMeanGradedCloseness;
  final double? deltaMeanOracleRank;

  /// True only for synthetic pools when off-mode matches PR 96 shape
  /// (mean graded ≥ floor and top-1 == 100%). Always false for real inventory.
  final bool offEqualsPr96Baseline;

  /// Share of builds whose optimizer top-1 completes the creator set bonus.
  final double? offSetMatchTop1Rate;
  final double? onSetMatchTop1Rate;
  final double? deltaSetMatchTop1Rate;

  /// `synthetic` or `real_inventory` — clarifies baseline claim scope.
  final String poolKind;

  Map<String, Object?> toJson() => {
        'poolKind': poolKind,
        'off': off.toJson(),
        'on': on.toJson(),
        'delta': {
          'top1Rate': deltaTop1Rate,
          'top5Rate': deltaTop5Rate,
          'meanGradedCloseness': deltaMeanGradedCloseness,
          'meanOracleRank': deltaMeanOracleRank,
          'setMatchTop1Rate': deltaSetMatchTop1Rate,
        },
        'offSetMatchTop1Rate': offSetMatchTop1Rate,
        'onSetMatchTop1Rate': onSetMatchTop1Rate,
        'offEqualsPr96Baseline': offEqualsPr96Baseline,
        'offEqualsPr96BaselineNote':
            'Synthetic-pool only; real inventory is expected false.',
      };
}

/// Run standard + synergy modes and return comparison metrics.
///
/// When [synergyByTarget] is null/empty, synergy mode fails closed to
/// standard order (off == on). Off-mode must match PR 96 numbers.
CreatorBenchmarkOffVsOn runCreatorBenchmarkOffVsOn({
  required List<CreatorBenchmarkTarget> targets,
  double baselineFloor = kCreatorBenchmarkMeanScoreFloor,
  int maxResults = 25,
  List<CandidatePiece>? inventoryCandidates,
  ExoticIdentityIndex? exoticIdentity,
  Map<String, SynergyRankingContext>? synergyByTarget,
}) {
  final offReport = runCreatorBenchmark(
    targets: targets,
    rankingMode: ArmorOptimizeRankingMode.standard,
    baselineFloor: baselineFloor,
    maxResults: maxResults,
    inventoryCandidates: inventoryCandidates,
    includeSynergyColumn: false,
    exoticIdentity: exoticIdentity,
  );
  final onReport = runCreatorBenchmark(
    targets: targets,
    rankingMode: ArmorOptimizeRankingMode.synergy,
    baselineFloor: baselineFloor,
    maxResults: maxResults,
    inventoryCandidates: inventoryCandidates,
    includeSynergyColumn: false,
    exoticIdentity: exoticIdentity,
    synergyByTarget: synergyByTarget,
  );

  final off = CreatorBenchmarkModeMetrics.fromReport(offReport);
  final on = CreatorBenchmarkModeMetrics.fromReport(onReport);
  final isSynthetic = inventoryCandidates == null;
  final offBaseline = isSynthetic &&
      off.meanGradedCloseness >= baselineFloor &&
      off.top1Rate == 1.0;
  final offSet = offReport.scores.isEmpty
      ? null
      : offReport.scores.where((s) => s.setBonusMet).length /
          offReport.scores.length;
  final onSet = onReport.scores.isEmpty
      ? null
      : onReport.scores.where((s) => s.setBonusMet).length /
          onReport.scores.length;

  return CreatorBenchmarkOffVsOn(
    off: off,
    on: on,
    deltaTop1Rate: on.top1Rate - off.top1Rate,
    deltaTop5Rate: on.top5Rate - off.top5Rate,
    deltaMeanGradedCloseness:
        on.meanGradedCloseness - off.meanGradedCloseness,
    deltaMeanOracleRank: (on.meanOracleRank == null || off.meanOracleRank == null)
        ? null
        : on.meanOracleRank! - off.meanOracleRank!,
    offEqualsPr96Baseline: offBaseline,
    offSetMatchTop1Rate: offSet,
    onSetMatchTop1Rate: onSet,
    deltaSetMatchTop1Rate:
        (offSet == null || onSet == null) ? null : onSet - offSet,
    poolKind: isSynthetic ? 'synthetic' : 'real_inventory',
  );
}

/// Build per-target synergy contexts from a coverage table (optional).
///
/// Uses exotic name + set-bonus keys as kit/text tags. Empty when the table
/// is unavailable.
Map<String, SynergyRankingContext> synergyContextsForTargets({
  required List<CreatorBenchmarkTarget> targets,
  required SynergyTagIndex? tagIndex,
  List<CandidatePiece>? inventoryCandidates,
  List<CandidatePiece> Function(CreatorBenchmarkTarget target)? syntheticPool,
}) {
  if (tagIndex == null) return const {};
  final out = <String, SynergyRankingContext>{};
  for (final target in targets) {
    final tags = <String, int>{};
    void addText(String? raw, int weight) {
      final text = raw?.trim();
      if (text == null || text.isEmpty) return;
      for (final tag in tagIndex.matchText(text)) {
        final key = tag.toLowerCase();
        final existing = tags[key];
        if (existing == null || weight > existing) tags[key] = weight;
      }
      for (final tag in tagIndex.matchItem(itemName: text)) {
        final key = tag.toLowerCase();
        final existing = tags[key];
        if (existing == null || weight > existing) tags[key] = weight;
      }
    }

    addText(target.exoticArmorName, kSynergyOriginWeights[SynergyTagOrigin.kit]!);
    for (final g in target.setGoals) {
      addText(g.setBonusKey, kSynergyOriginWeights[SynergyTagOrigin.kit]!);
    }

    final pool = inventoryCandidates ??
        (syntheticPool != null
            ? syntheticPool(target)
            : syntheticPoolForCreatorTarget(target));
    final names = <int, String?>{
      for (final p in pool)
        if (p.itemName != null) p.itemHash: p.itemName,
    };
    final itemTags = tagIndex.tagsByItemHash(
      itemHashes: pool.map((p) => p.itemHash),
      itemNamesByHash: names,
    );
    out[target.dimId] = SynergyRankingContext(
      tagWeights: tags,
      itemTagsByHash: {
        for (final e in itemTags.entries) e.key: e.value.toList(),
      },
    );
  }
  return out;
}

/// Markdown for committed / private off-vs-on reports.
String creatorBenchmarkOffVsOnMarkdown(CreatorBenchmarkOffVsOn cmp) {
  final buf = StringBuffer();
  buf.writeln('# Creator benchmark — synergy off vs on');
  buf.writeln();
  buf.writeln('| Metric | Off | On | Delta |');
  buf.writeln('| --- | ---: | ---: | ---: |');
  buf.writeln(
    '| Top-1 rate | ${_pct(cmp.off.top1Rate)} | ${_pct(cmp.on.top1Rate)} | '
    '${_pctDelta(cmp.deltaTop1Rate)} |',
  );
  buf.writeln(
    '| Top-5 rate | ${_pct(cmp.off.top5Rate)} | ${_pct(cmp.on.top5Rate)} | '
    '${_pctDelta(cmp.deltaTop5Rate)} |',
  );
  buf.writeln(
    '| Mean graded closeness | ${cmp.off.meanGradedCloseness.toStringAsFixed(4)} | '
    '${cmp.on.meanGradedCloseness.toStringAsFixed(4)} | '
    '${cmp.deltaMeanGradedCloseness.toStringAsFixed(4)} |',
  );
  buf.writeln(
    '| Mean oracle rank | ${_rank(cmp.off.meanOracleRank)} | '
    '${_rank(cmp.on.meanOracleRank)} | '
    '${_rankDelta(cmp.deltaMeanOracleRank)} |',
  );
  if (cmp.offSetMatchTop1Rate != null && cmp.onSetMatchTop1Rate != null) {
    buf.writeln(
      '| Top-1 set-match rate | ${_pct(cmp.offSetMatchTop1Rate!)} | '
      '${_pct(cmp.onSetMatchTop1Rate!)} | '
      '${_pctDelta(cmp.deltaSetMatchTop1Rate ?? 0)} |',
    );
  }
  buf.writeln();
  buf.writeln('- Pool: `${cmp.poolKind}`');
  buf.writeln(
    '- Off equals PR 96 synthetic baseline shape: '
    '${cmp.offEqualsPr96Baseline}'
    '${cmp.poolKind == 'real_inventory' ? ' (expected false for real inventory)' : ''}',
  );
  buf.writeln('- Builds: ${cmp.off.total}');
  return buf.toString();
}

String _pct(double v) => '${(v * 100).toStringAsFixed(2)}%';
String _pctDelta(double v) {
  final sign = v > 0 ? '+' : '';
  return '$sign${(v * 100).toStringAsFixed(2)} pp';
}

String _rank(double? v) => v == null ? '—' : v.toStringAsFixed(2);
String _rankDelta(double? v) {
  if (v == null) return '—';
  final sign = v > 0 ? '+' : '';
  return '$sign${v.toStringAsFixed(2)}';
}
