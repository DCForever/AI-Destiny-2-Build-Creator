/// Partial-spec hold-out synergy benchmark (DBD-42 set-first / fill-in).
///
/// For each creator loadout: give only exotic + subclass + one keyword from
/// the build name; leave that build out of the derivation corpus; measure
/// whether top-1 completes the creator's actual set bonus (off vs on).
library;

import '../evaluators/optimizer_pipeline.dart';
import '../evaluators/optimizer_synergy.dart';
import '../models/equipment.dart';
import '../models/optimizer.dart';
import '../warlock_matrix/derive_armor_set_from_spec.dart';
import '../warlock_matrix/parse_armor_set_proposal.dart';
import 'creator_benchmark.dart' show filterPoolForBoundedOracle;
import 'creator_benchmark_identity.dart';
import 'creator_benchmark_pool.dart';
import 'creator_benchmark_types.dart';

/// Reconstruct Mario-style proposal text from snapshot set goals.
String? proposalTextFromSetGoals(List<SetBonusCoverageGoal> goals) {
  if (goals.isEmpty) return null;
  if (goals.length == 1) {
    final g = goals.single;
    return '${g.minPieces}pc ${g.setBonusKey}';
  }
  if (goals.length == 2 &&
      goals.every((g) => g.minPieces == 2)) {
    return '2pc ${goals[0].setBonusKey} + 2pc ${goals[1].setBonusKey}';
  }
  return null;
}

/// Subclass key from creator snapshot path (`…/strand`, `exotics/X/solar`, …).
String? subclassKeyFromCreatorPath(String? path) {
  if (path == null) return null;
  final parts = path.split('/').where((p) => p.trim().isNotEmpty).toList();
  if (parts.isEmpty) return null;
  final last = parts.last.trim().toLowerCase();
  const known = {
    'solar',
    'void',
    'arc',
    'stasis',
    'strand',
    'prismatic',
  };
  if (known.contains(last)) return last;
  return null;
}

/// Keyword from build name: prefer a content word (≥4 letters), else first token.
String keywordFromCreatorName(String name) {
  final tokens = name
      .split(RegExp(r'[^A-Za-z0-9]+'))
      .where((t) => t.trim().isNotEmpty)
      .toList();
  if (tokens.isEmpty) return name.trim();
  const stop = {
    'the',
    'and',
    'for',
    'with',
    'build',
    'warlock',
    'pve',
    'pvp',
    'easy',
    'best',
    'meta',
    'equipped',
  };
  for (final t in tokens) {
    final lower = t.toLowerCase();
    if (lower.length >= 4 && !stop.contains(lower)) return t;
  }
  return tokens.first;
}

/// Corpus row from a creator snapshot target.
ArmorSetCorpusEntry corpusEntryFromCreatorTarget(CreatorBenchmarkTarget t) {
  final subclass = subclassKeyFromCreatorPath(t.path) ?? '';
  return ArmorSetCorpusEntry(
    id: t.dimId,
    exoticName: t.exoticArmorName ?? '',
    subclassKey: subclass,
    name: t.name,
    armorSetProposal: proposalTextFromSetGoals(t.setGoals),
  );
}

List<SetBonusCoverageGoal> goalsFromParsedPieces(
  List<ParsedArmorSetPiece> pieces,
) {
  return [
    for (final p in pieces)
      SetBonusCoverageGoal(setBonusKey: p.familyName, minPieces: p.pieces),
  ];
}

/// Per-build partial-spec outcome.
class PartialSpecBuildResult {
  const PartialSpecBuildResult({
    required this.dimId,
    required this.keyword,
    required this.subclassKey,
    required this.deriveRule,
    required this.deriveReason,
    required this.offSetMatchTop1,
    required this.onSetMatchTop1,
    required this.derivedProposal,
  });

  final String dimId;
  final String keyword;
  final String subclassKey;
  final String deriveRule;
  final String deriveReason;
  final bool offSetMatchTop1;
  final bool onSetMatchTop1;
  final String? derivedProposal;

  Map<String, Object?> toJson() => {
        'dimId': dimId,
        'keyword': keyword,
        'subclassKey': subclassKey,
        'deriveRule': deriveRule,
        'deriveReason': deriveReason,
        'offSetMatchTop1': offSetMatchTop1,
        'onSetMatchTop1': onSetMatchTop1,
        'derivedProposal': derivedProposal,
      };
}

/// Aggregate partial-spec off vs on.
class PartialSpecOffVsOn {
  const PartialSpecOffVsOn({
    required this.total,
    required this.scored,
    required this.offSetMatchRate,
    required this.onSetMatchRate,
    required this.deltaSetMatchRate,
    required this.derivedTargetRate,
    required this.results,
    this.derivedTargetRateWithoutExoticSubclassMajority,
    this.deriveRuleCounts = const {},
  });

  final int total;
  final int scored;
  final double offSetMatchRate;
  final double onSetMatchRate;
  final double deltaSetMatchRate;
  final double derivedTargetRate;
  final List<PartialSpecBuildResult> results;

  /// Derived rate when [includeExoticSubclassMajority] is false (before DBD-45).
  final double? derivedTargetRateWithoutExoticSubclassMajority;

  /// Counts of [ArmorSetDeriveRule] names among scored builds.
  final Map<String, int> deriveRuleCounts;

  Map<String, Object?> toJson() => {
        'total': total,
        'scored': scored,
        'offSetMatchRate': offSetMatchRate,
        'onSetMatchRate': onSetMatchRate,
        'deltaSetMatchRate': deltaSetMatchRate,
        'derivedTargetRate': derivedTargetRate,
        if (derivedTargetRateWithoutExoticSubclassMajority != null)
          'derivedTargetRateWithoutExoticSubclassMajority':
              derivedTargetRateWithoutExoticSubclassMajority,
        if (deriveRuleCounts.isNotEmpty) 'deriveRuleCounts': deriveRuleCounts,
        // Aggregates only in committed reports — omit per-build by default.
      };

  Map<String, Object?> toPrivateJson() => {
        ...toJson(),
        'results': [for (final r in results) r.toJson()],
      };
}

bool _top1MeetsCreatorSet(
  ArmorOptimizeResponse response,
  CreatorBenchmarkTarget target,
) {
  if (response.combinations.isEmpty) return false;
  if (target.setGoals.isEmpty) return false;
  return combinationMatchesPreferredSet(
    response.combinations.first,
    SynergyPreferredSetTarget(primaryGoals: target.setGoals),
  );
}

/// Hold-out partial-spec benchmark (headline set-match metric).
PartialSpecOffVsOn runPartialSpecSetMatchBenchmark({
  required List<CreatorBenchmarkTarget> targets,
  List<CandidatePiece>? inventoryCandidates,
  ExoticIdentityIndex? exoticIdentity,
  Map<String, SynergyRankingContext>? synergyByTarget,
  int maxResults = 25,
  bool includeExoticSubclassMajority = true,
  bool measureLegacyDerivedRate = true,
}) {
  final corpus = [
    for (final t in targets) corpusEntryFromCreatorTarget(t),
  ];
  final results = <PartialSpecBuildResult>[];
  var offHits = 0;
  var onHits = 0;
  var scored = 0;
  var derived = 0;
  var derivedLegacy = 0;
  final ruleCounts = <String, int>{};

  for (final target in targets) {
    final exotic = target.exoticArmorName?.trim() ?? '';
    final subclass = subclassKeyFromCreatorPath(target.path);
    if (exotic.isEmpty || subclass == null || target.setGoals.isEmpty) {
      continue;
    }
    final keyword = keywordFromCreatorName(target.name);
    final derivedTarget = deriveArmorSetFromSpec(
      exoticName: exotic,
      subclassKey: subclass,
      keyword: keyword,
      corpus: corpus,
      excludeIds: {target.dimId},
      includeExoticSubclassMajority: includeExoticSubclassMajority,
    );
    if (derivedTarget.hasTarget) derived += 1;
    ruleCounts[derivedTarget.rule.name] =
        (ruleCounts[derivedTarget.rule.name] ?? 0) + 1;
    if (measureLegacyDerivedRate) {
      final legacy = deriveArmorSetFromSpec(
        exoticName: exotic,
        subclassKey: subclass,
        keyword: keyword,
        corpus: corpus,
        excludeIds: {target.dimId},
        includeExoticSubclassMajority: false,
      );
      if (legacy.hasTarget) derivedLegacy += 1;
    }

    final pool = inventoryCandidates != null
        ? filterPoolForBoundedOracle(
            pool: inventoryCandidates,
            target: target,
            exoticIdentity: exoticIdentity,
          )
        : syntheticPoolForCreatorTarget(target);

    // Partial spec: lock exotic only — no hard setBonusGoals.
    final primaryHash = target.exoticArmorHash;
    final equivalents = primaryHash == null
        ? null
        : (exoticIdentity?.equivalents(primaryHash) ?? {primaryHash});
    final constraints = KitConstraints(
      lockedExoticItemHash: primaryHash,
      lockedExoticEquivalentHashes: equivalents,
    );

    final off = optimizeArmorCore(
      ArmorOptimizeRequest(
        candidates: pool,
        constraints: constraints,
        statPriorities: target.statPriorities,
        rankingMode: ArmorOptimizeRankingMode.standard,
        maxResults: maxResults,
        classType: GuardianClass.warlock.wireName,
      ),
    );

    final synergy = synergyByTarget?[target.dimId];
    final primary = goalsFromParsedPieces(derivedTarget.primaryGoals);
    final alt = goalsFromParsedPieces(derivedTarget.altGoals);
    final on = optimizeArmorCore(
      ArmorOptimizeRequest(
        candidates: pool,
        constraints: constraints,
        statPriorities: target.statPriorities,
        rankingMode: ArmorOptimizeRankingMode.synergy,
        synergyTagWeights: synergy?.tagWeights ?? const {},
        synergyItemTagsByHash: synergy?.itemTagsByHash ?? const {},
        synergyPreferredSetGoals: primary,
        synergyPreferredAltSetGoals: alt,
        synergySetReason: derivedTarget.reason,
        maxResults: maxResults,
        classType: GuardianClass.warlock.wireName,
      ),
    );

    final offMatch = _top1MeetsCreatorSet(off, target);
    final onMatch = _top1MeetsCreatorSet(on, target);
    scored += 1;
    if (offMatch) offHits += 1;
    if (onMatch) onHits += 1;

    results.add(
      PartialSpecBuildResult(
        dimId: target.dimId,
        keyword: keyword,
        subclassKey: subclass,
        deriveRule: derivedTarget.rule.name,
        deriveReason: derivedTarget.reason,
        offSetMatchTop1: offMatch,
        onSetMatchTop1: onMatch,
        derivedProposal: derivedTarget.rawProposal,
      ),
    );
  }

  final offRate = scored == 0 ? 0.0 : offHits / scored;
  final onRate = scored == 0 ? 0.0 : onHits / scored;
  return PartialSpecOffVsOn(
    total: targets.length,
    scored: scored,
    offSetMatchRate: offRate,
    onSetMatchRate: onRate,
    deltaSetMatchRate: onRate - offRate,
    derivedTargetRate: scored == 0 ? 0.0 : derived / scored,
    derivedTargetRateWithoutExoticSubclassMajority:
        measureLegacyDerivedRate && scored > 0 ? derivedLegacy / scored : null,
    deriveRuleCounts: Map<String, int>.unmodifiable(ruleCounts),
    results: results,
  );
}

String partialSpecOffVsOnMarkdown(PartialSpecOffVsOn cmp) {
  final buf = StringBuffer();
  buf.writeln('# Creator benchmark — partial-spec set match (hold-out)');
  buf.writeln();
  buf.writeln('| Metric | Off | On | Delta |');
  buf.writeln('| --- | ---: | ---: | ---: |');
  buf.writeln(
    '| Top-1 set-match rate | ${_pct(cmp.offSetMatchRate)} | '
    '${_pct(cmp.onSetMatchRate)} | ${_pctDelta(cmp.deltaSetMatchRate)} |',
  );
  buf.writeln();
  buf.writeln('- Scored builds: ${cmp.scored} / ${cmp.total}');
  buf.writeln(
    '- Derived a set target (rules 1–3): ${_pct(cmp.derivedTargetRate)}',
  );
  final legacy = cmp.derivedTargetRateWithoutExoticSubclassMajority;
  if (legacy != null) {
    buf.writeln(
      '- Derived without exotic+subclass majority (rules 1+3 only): '
      '${_pct(legacy)}',
    );
    buf.writeln(
      '- Coverage lift from exotic+subclass majority: '
      '${_pctDelta(cmp.derivedTargetRate - legacy)}',
    );
  }
  if (cmp.deriveRuleCounts.isNotEmpty) {
    buf.writeln('- Derive rule counts: ${cmp.deriveRuleCounts}');
  }
  buf.writeln(
    '- Headline: hold-out partial spec (exotic + subclass + keyword); '
    'self excluded from corpus.',
  );
  return buf.toString();
}

String _pct(double v) => '${(v * 100).toStringAsFixed(2)}%';
String _pctDelta(double v) {
  final sign = v > 0 ? '+' : '';
  return '$sign${(v * 100).toStringAsFixed(2)} pp';
}
