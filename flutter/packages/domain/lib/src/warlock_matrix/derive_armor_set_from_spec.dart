/// Derive an armor set target from a partial build spec (DBD-42 / DBD-45).
///
/// Order: (1) most common `armor_set_proposal` among creators with the same
/// exotic + subclass whose notes/loop mention [keyword] (hold-out safe);
/// (2) most common proposal among same exotic + subclass (no keyword);
/// (3) keyword/verb match against `armor_set_reason` or proposal set text;
/// (4) no target → stats-only. Read-only; never writes Mario files.
library;

import 'parse_armor_set_proposal.dart';
import 'warlock_matrix_build.dart';

/// One corpus row used for derivation (matrix or benchmark snapshot).
class ArmorSetCorpusEntry {
  const ArmorSetCorpusEntry({
    required this.id,
    required this.exoticName,
    required this.subclassKey,
    this.name,
    this.loop,
    this.does,
    this.note,
    this.armorSetProposal,
    this.armorSetReason,
  });

  factory ArmorSetCorpusEntry.fromWarlockMatrix(
    WarlockMatrixBuild build, {
    String? id,
  }) {
    final dim = build.dimLink?.trim();
    return ArmorSetCorpusEntry(
      id: id ??
          (dim != null && dim.isNotEmpty
              ? dim
              : '${build.exoticName}|${build.subclassKey}|${build.name}'),
      exoticName: build.exoticName,
      subclassKey: build.subclassKey,
      name: build.name,
      loop: build.loop,
      does: build.does,
      note: build.note,
      armorSetProposal: build.armorSetProposal,
      armorSetReason: build.armorSetReason,
    );
  }

  final String id;
  final String exoticName;
  final String subclassKey;
  final String? name;
  final String? loop;
  final String? does;
  final String? note;
  final String? armorSetProposal;
  final String? armorSetReason;
}

/// Which derivation rule produced the set target.
enum ArmorSetDeriveRule {
  /// Exotic + subclass + keyword peer majority.
  creatorMajority,
  /// Exotic + subclass peer majority (no keyword) — DBD-45 coverage.
  exoticSubclassMajority,
  /// Keyword hit on armor_set_reason / proposal set text.
  reasonOrSetText,
  none,
}

/// Result of [deriveArmorSetFromSpec].
class DerivedArmorSetTarget {
  const DerivedArmorSetTarget({
    required this.rule,
    required this.reason,
    this.rawProposal,
    this.primaryGoals = const [],
    this.altGoals = const [],
  });

  const DerivedArmorSetTarget.none({
    String reason = 'No set target (stats only)',
  }) : this(
          rule: ArmorSetDeriveRule.none,
          reason: reason,
        );

  final ArmorSetDeriveRule rule;
  final String reason;
  final String? rawProposal;
  final List<ParsedArmorSetPiece> primaryGoals;
  final List<ParsedArmorSetPiece> altGoals;

  bool get hasTarget =>
      rule != ArmorSetDeriveRule.none && primaryGoals.isNotEmpty;
}

/// Parse primary + optional `(alt: …)` phrase (alt counts as a match).
({ArmorSetProposalParseResult primary, ArmorSetProposalParseResult? alt})
    parseArmorSetProposalPrimaryAndAlt(String? raw) {
  if (raw == null) {
    return (
      primary: const ArmorSetProposalParseResult(),
      alt: null,
    );
  }
  final trimmed = raw.trim();
  if (trimmed.isEmpty) {
    return (
      primary: const ArmorSetProposalParseResult(),
      alt: null,
    );
  }
  final lower = trimmed.toLowerCase();
  final altAt = lower.indexOf('(alt:');
  String primaryText = trimmed;
  String? altText;
  if (altAt >= 0) {
    primaryText = trimmed.substring(0, altAt).trimRight();
    final close = trimmed.indexOf(')', altAt);
    final inner = close < 0
        ? trimmed.substring(altAt + 5).trim()
        : trimmed.substring(altAt + 5, close).trim();
    altText = inner.isEmpty ? null : inner;
  }
  return (
    primary: parseArmorSetProposal(primaryText),
    alt: altText == null ? null : parseArmorSetProposal(altText),
  );
}

/// Derive set target from partial spec. [excludeIds] enables hold-out.
///
/// When [includeExoticSubclassMajority] is false, skips rule 2 (legacy
/// keyword-only path used for before/after coverage measurement).
DerivedArmorSetTarget deriveArmorSetFromSpec({
  required String exoticName,
  required String subclassKey,
  required String keyword,
  required List<ArmorSetCorpusEntry> corpus,
  Set<String> excludeIds = const {},
  bool includeExoticSubclassMajority = true,
}) {
  final exotic = exoticName.trim().toLowerCase();
  final subclass = subclassKey.trim().toLowerCase();
  final key = keyword.trim().toLowerCase();
  if (exotic.isEmpty || subclass.isEmpty) {
    return const DerivedArmorSetTarget.none(
      reason: 'No set target (missing exotic or subclass)',
    );
  }

  final peers = <ArmorSetCorpusEntry>[
    for (final row in corpus)
      if (!excludeIds.contains(row.id) &&
          row.exoticName.trim().toLowerCase() == exotic &&
          row.subclassKey.trim().toLowerCase() == subclass)
        row,
  ];

  // Rule 1: exotic + subclass + keyword peer majority.
  if (key.isNotEmpty) {
    final keyed = <ArmorSetCorpusEntry>[
      for (final row in peers)
        if (_rowMentionsKeyword(row, key)) row,
    ];
    final majority = _mostCommonProposal(keyed);
    if (majority != null) {
      final parsed = parseArmorSetProposalPrimaryAndAlt(majority.proposal);
      if (parsed.primary.hasGoals) {
        return DerivedArmorSetTarget(
          rule: ArmorSetDeriveRule.creatorMajority,
          reason:
              'Most common set among ${majority.count} creators with '
              '${exoticName.trim()} + ${subclassKey.trim()} + \'$keyword\'',
          rawProposal: majority.proposal,
          primaryGoals: parsed.primary.pieces,
          altGoals: parsed.alt?.pieces ?? const [],
        );
      }
    }
  }

  // Rule 2: exotic + subclass majority (no keyword) — DBD-45 coverage.
  if (includeExoticSubclassMajority) {
    final majority = _mostCommonProposal(peers);
    if (majority != null) {
      final parsed = parseArmorSetProposalPrimaryAndAlt(majority.proposal);
      if (parsed.primary.hasGoals) {
        return DerivedArmorSetTarget(
          rule: ArmorSetDeriveRule.exoticSubclassMajority,
          reason:
              'Most common set among ${majority.count} creators with '
              '${exoticName.trim()} + ${subclassKey.trim()} (no keyword)',
          rawProposal: majority.proposal,
          primaryGoals: parsed.primary.pieces,
          altGoals: parsed.alt?.pieces ?? const [],
        );
      }
    }
  }

  // Rule 3: keyword against armor_set_reason or proposal set-family text.
  if (key.isNotEmpty) {
    final reasonHits = <ArmorSetCorpusEntry>[
      for (final row in peers)
        if (_reasonOrSetTextMentions(row, key)) row,
    ];
    final majority = _mostCommonProposal(reasonHits);
    if (majority != null) {
      final parsed = parseArmorSetProposalPrimaryAndAlt(majority.proposal);
      if (parsed.primary.hasGoals) {
        return DerivedArmorSetTarget(
          rule: ArmorSetDeriveRule.reasonOrSetText,
          reason:
              'Matched \'$keyword\' in armor_set_reason / set text '
              '(${majority.count} peers)',
          rawProposal: majority.proposal,
          primaryGoals: parsed.primary.pieces,
          altGoals: parsed.alt?.pieces ?? const [],
        );
      }
    }
  }

  return const DerivedArmorSetTarget.none();
}

bool _rowMentionsKeyword(ArmorSetCorpusEntry row, String key) {
  return _contains(row.name, key) ||
      _contains(row.loop, key) ||
      _contains(row.does, key) ||
      _contains(row.note, key);
}

bool _reasonOrSetTextMentions(ArmorSetCorpusEntry row, String key) {
  if (_contains(row.armorSetReason, key)) return true;
  final proposal = row.armorSetProposal?.trim();
  if (proposal == null || proposal.isEmpty) return false;
  if (_loose(proposal) == 'no strong fit') return false;
  return _contains(proposal, key);
}

bool _contains(String? hay, String key) {
  if (hay == null || hay.isEmpty || key.isEmpty) return false;
  return hay.toLowerCase().contains(key);
}

String _loose(String text) =>
    text.toLowerCase().replaceAll(RegExp(r'\s+'), ' ').trim();

({String proposal, int count})? _mostCommonProposal(
  List<ArmorSetCorpusEntry> rows,
) {
  final counts = <String, int>{};
  for (final row in rows) {
    final raw = row.armorSetProposal?.trim();
    if (raw == null || raw.isEmpty) continue;
    if (_loose(raw) == 'no strong fit') continue;
    counts[raw] = (counts[raw] ?? 0) + 1;
  }
  if (counts.isEmpty) return null;
  var best = counts.entries.first;
  for (final e in counts.entries) {
    if (e.value > best.value ||
        (e.value == best.value && e.key.compareTo(best.key) < 0)) {
      best = e;
    }
  }
  return (proposal: best.key, count: best.value);
}
