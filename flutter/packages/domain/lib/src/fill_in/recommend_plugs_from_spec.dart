/// Synergy aspect / fragment / armor-mod recommendations (DBD-44).
///
/// Order: (1) plugs named by creators with the same exotic + subclass whose
/// notes/loop mention [keyword] (hold-out safe); (2) keyword match on
/// candidate name/description; (3) nothing. Read-only — no equip / Bungie.
library;

/// Kind of subclass/armor plug to recommend.
enum PlugRecommendKind { aspect, fragment, armorMod }

/// One peer row (matrix / DIM-enriched fixture).
class PlugPeerCorpusEntry {
  const PlugPeerCorpusEntry({
    required this.id,
    required this.exoticName,
    required this.subclassKey,
    this.name,
    this.loop,
    this.does,
    this.note,
    this.aspectNames = const [],
    this.fragmentNames = const [],
    this.modNames = const [],
  });

  final String id;
  final String exoticName;
  final String subclassKey;
  final String? name;
  final String? loop;
  final String? does;
  final String? note;
  final List<String> aspectNames;
  final List<String> fragmentNames;
  final List<String> modNames;
}

/// Candidate plug with optional description for keyword match.
class PlugCandidate {
  const PlugCandidate({
    required this.name,
    required this.kind,
    this.description,
    this.hash,
  });

  final String name;
  final PlugRecommendKind kind;
  final String? description;
  final int? hash;
}

/// One recommended pick.
class PlugRecommendationPick {
  const PlugRecommendationPick({
    required this.name,
    required this.kind,
    required this.reason,
    required this.score,
    this.hash,
  });

  final String name;
  final PlugRecommendKind kind;
  final String reason;
  final int score;
  final int? hash;
}

/// Top picks for one plug kind.
class PlugKindRecommendations {
  const PlugKindRecommendations({
    required this.kind,
    required this.picks,
  });

  final PlugRecommendKind kind;
  final List<PlugRecommendationPick> picks;
}

/// Full recommendation result.
class PlugRecommendResult {
  const PlugRecommendResult({
    required this.byKind,
    required this.rule,
    required this.reason,
  });

  final List<PlugKindRecommendations> byKind;
  final String rule;
  final String reason;
}

/// Split DIM subclass plug names into abilities / aspects / fragments.
///
/// Mirrors host [splitSubclassPlugs] when length ≥ 7 (5 abilities + 2 aspects).
({List<String> abilities, List<String> aspects, List<String> fragments})
    splitSubclassPlugNames(List<String> plugs) {
  final names = [
    for (final n in plugs)
      if (n.trim().isNotEmpty) n.trim(),
  ];
  if (names.length >= 7) {
    return (
      abilities: names.sublist(0, 5),
      aspects: names.sublist(5, 7),
      fragments: names.sublist(7),
    );
  }
  if (names.length >= 5) {
    return (
      abilities: names.sublist(0, 5),
      aspects: names.length > 5 ? names.sublist(5) : const <String>[],
      fragments: const <String>[],
    );
  }
  return (
    abilities: names,
    aspects: const <String>[],
    fragments: const <String>[],
  );
}

/// Recommend up to [maxPerKind] plugs for each requested empty kind.
PlugRecommendResult recommendPlugsFromSpec({
  required String exoticName,
  required String subclassKey,
  required String keyword,
  required List<PlugPeerCorpusEntry> corpus,
  required List<PlugCandidate> candidates,
  required Set<PlugRecommendKind> emptyKinds,
  Set<String> excludeIds = const {},
  int maxPerKind = 3,
  int maxAspects = 2,
}) {
  if (emptyKinds.isEmpty) {
    return const PlugRecommendResult(
      byKind: [],
      rule: 'none',
      reason: 'No empty aspect/fragment/mod slots',
    );
  }

  final peerCounts = _peerNameCounts(
    exoticName: exoticName,
    subclassKey: subclassKey,
    keyword: keyword,
    corpus: corpus,
    excludeIds: excludeIds,
  );

  final key = keyword.trim().toLowerCase();
  final byKind = <PlugKindRecommendations>[];
  var usedPeer = false;
  var usedKeyword = false;

  for (final kind in PlugRecommendKind.values) {
    if (!emptyKinds.contains(kind)) continue;
    final limit = kind == PlugRecommendKind.aspect ? maxAspects : maxPerKind;
    final scored = <PlugRecommendationPick>[];
    for (final c in candidates) {
      if (c.kind != kind) continue;
      final nameKey = c.name.trim().toLowerCase();
      if (nameKey.isEmpty) continue;
      final peerCount = peerCounts[kind]?[nameKey] ?? 0;
      var score = 0;
      String? reason;
      if (peerCount > 0) {
        score += 1000 + peerCount * 10;
        reason =
            'Used by $peerCount creators with ${exoticName.trim()} + '
            '${subclassKey.trim()}'
            '${key.isEmpty ? '' : " + '$keyword'"}';
        usedPeer = true;
      }
      if (key.isNotEmpty && _mentions(c, key)) {
        score += 25;
        reason ??= 'Matches keyword \'$keyword\'';
        usedKeyword = true;
      }
      if (score <= 0) continue;
      scored.add(
        PlugRecommendationPick(
          name: c.name.trim(),
          kind: kind,
          reason: reason ?? 'Synergy match',
          score: score,
          hash: c.hash,
        ),
      );
    }
    scored.sort((a, b) {
      final byScore = b.score.compareTo(a.score);
      if (byScore != 0) return byScore;
      return a.name.compareTo(b.name);
    });
    byKind.add(
      PlugKindRecommendations(
        kind: kind,
        picks: scored.take(limit).toList(growable: false),
      ),
    );
  }

  if (usedPeer) {
    return PlugRecommendResult(
      byKind: byKind,
      rule: 'creatorPeers',
      reason: 'Creator plugs for same exotic + subclass + keyword',
    );
  }
  if (usedKeyword) {
    return PlugRecommendResult(
      byKind: byKind,
      rule: 'keywordOrElement',
      reason: 'Keyword match on aspect/fragment/mod text',
    );
  }
  return PlugRecommendResult(
    byKind: byKind,
    rule: 'none',
    reason: 'No plug recommendations',
  );
}

Map<PlugRecommendKind, Map<String, int>> _peerNameCounts({
  required String exoticName,
  required String subclassKey,
  required String keyword,
  required List<PlugPeerCorpusEntry> corpus,
  required Set<String> excludeIds,
}) {
  final exotic = exoticName.trim().toLowerCase();
  final subclass = subclassKey.trim().toLowerCase();
  final key = keyword.trim().toLowerCase();
  if (exotic.isEmpty || subclass.isEmpty) {
    return {
      for (final k in PlugRecommendKind.values) k: const <String, int>{},
    };
  }

  final peers = <PlugPeerCorpusEntry>[
    for (final row in corpus)
      if (!excludeIds.contains(row.id) &&
          row.exoticName.trim().toLowerCase() == exotic &&
          row.subclassKey.trim().toLowerCase() == subclass)
        row,
  ];
  final keyed = key.isEmpty
      ? peers
      : [
          for (final row in peers)
            if (_rowMentions(row, key)) row,
        ];
  final pool = keyed.isNotEmpty ? keyed : peers;

  Map<String, int> count(List<String> Function(PlugPeerCorpusEntry) names) {
    final out = <String, int>{};
    for (final row in pool) {
      for (final n in names(row)) {
        final k = n.trim().toLowerCase();
        if (k.isEmpty) continue;
        out[k] = (out[k] ?? 0) + 1;
      }
    }
    return out;
  }

  return {
    PlugRecommendKind.aspect: count((r) => r.aspectNames),
    PlugRecommendKind.fragment: count((r) => r.fragmentNames),
    PlugRecommendKind.armorMod: count((r) => r.modNames),
  };
}

bool _rowMentions(PlugPeerCorpusEntry row, String key) {
  return _contains(row.name, key) ||
      _contains(row.loop, key) ||
      _contains(row.does, key) ||
      _contains(row.note, key) ||
      row.aspectNames.any((n) => n.toLowerCase().contains(key)) ||
      row.fragmentNames.any((n) => n.toLowerCase().contains(key)) ||
      row.modNames.any((n) => n.toLowerCase().contains(key));
}

bool _mentions(PlugCandidate c, String key) {
  return _contains(c.name, key) || _contains(c.description, key);
}

bool _contains(String? hay, String key) {
  if (hay == null || hay.isEmpty || key.isEmpty) return false;
  return hay.toLowerCase().contains(key);
}

String plugRecommendKindLabel(PlugRecommendKind kind) {
  switch (kind) {
    case PlugRecommendKind.aspect:
      return 'Aspects';
    case PlugRecommendKind.fragment:
      return 'Fragments';
    case PlugRecommendKind.armorMod:
      return 'Armor mods';
  }
}
