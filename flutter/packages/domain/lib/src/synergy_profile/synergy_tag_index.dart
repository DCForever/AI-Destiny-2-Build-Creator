import '../synergy_assets/synergy_coverage.dart';
import 'synergy_profile.dart';

/// Deterministic case-insensitive aliases/inflections for bundled table tags.
///
/// Only emitted when the target canonical tag exists in the loaded [SynergyTable].
const Map<String, List<String>> kSynergyTagAliases = <String, List<String>>{
  'heal': ['heals', 'healing'],
  'void overshield': ['overshield', 'overshields', 'void overshields'],
  'class ability': ['rift', 'rifts', 'dodge', 'barricade'],
  'weapon damage': ['damage buff', 'bonus damage', 'increased damage'],
  'scorch': ['scorches', 'scorched', 'scorching'],
  'ignition': ['ignite', 'ignites', 'ignited', 'igniting', 'ignitions'],
  'jolt': ['jolts', 'jolted', 'jolting'],
  'weaken': ['weakens', 'weakened', 'weakening'],
  'suppression': ['suppress', 'suppresses', 'suppressed', 'suppressing'],
  'blind': ['blinds', 'blinded', 'blinding'],
  'slow': ['slows', 'slowed', 'slowing'],
  'freeze': ['freezes', 'froze', 'frozen', 'freezing'],
  'shatter': ['shatters', 'shattered', 'shattering'],
  'suspend': ['suspends', 'suspended', 'suspending'],
  'unravel': ['unravels', 'unraveled', 'unraveling', 'unravelling'],
  'sever': ['severs', 'severed', 'severing'],
  'devour': ['devours', 'devoured', 'devouring'],
  'cure': ['cures', 'cured', 'curing'],
  'exhaust': ['exhausts', 'exhausted', 'exhausting'],
  'amplified': ['amplify', 'amplifies', 'amplifying'],
  'invisibility': ['invisible'],
  'volatile': ['volatiles'],
  'threadling': ['threadlings'],
  'firesprite': ['firesprites'],
  'ionic trace': ['ionic traces'],
  'tangle': ['tangles'],
  'stasis shard': ['stasis shards'],
  'stasis crystal': ['stasis crystals'],
  'void breach': ['void breaches'],
  'orb of power': ['orbs of power'],
  'grenade': ['grenades'],
  'melee': ['melees'],
  'finisher': ['finishers'],
  'reload': ['reloading', 'reload speed'],
};

class _NamedItemTags {
  const _NamedItemTags(this.nameLower, this.tags);
  final String nameLower;
  final List<String> tags;
}

/// Indexed view of a [SynergyTable] for hash/name/text/kit tag lookup.
///
/// Pure Dart — no I/O. Shared by [buildSynergyProfile] and optimizer ranking.
class SynergyTagIndex {
  SynergyTagIndex(SynergyTable table) {
    for (final row in table.rows) {
      final rowTags = _extractRowTags(row);
      if (rowTags.isNotEmpty) {
        (_rowsByHash[row.itemHash] ??= <String>{}).addAll(rowTags);
        final nameLower = row.itemName.trim().toLowerCase();
        if (nameLower.isNotEmpty) {
          (_rowsByNameLower[nameLower] ??= <String>{}).addAll(rowTags);
        }
      }
      _indexVocabulary(row);
    }
    for (final entry in _rowsByNameLower.entries) {
      if (entry.key.contains(' ') && entry.key.length >= 8) {
        _multiWordItems.add(_NamedItemTags(entry.key, entry.value.toList()));
      }
    }
    for (final entry in kSynergyTagAliases.entries) {
      final canonical = _canonicalByLower[entry.key];
      if (canonical == null) continue;
      for (final alias in entry.value) {
        _phraseToCanonical.putIfAbsent(alias, () => canonical);
      }
    }
  }

  final Map<String, String> _canonicalByLower = <String, String>{};
  final Map<String, String> _phraseToCanonical = <String, String>{};
  final Map<int, Set<String>> _rowsByHash = <int, Set<String>>{};
  final Map<String, Set<String>> _rowsByNameLower = <String, Set<String>>{};
  final List<_NamedItemTags> _multiWordItems = <_NamedItemTags>[];

  void _indexVocabulary(SynergyRow row) {
    void addAll(List<String> tags, {bool allowFreeText = true}) {
      for (final raw in tags) {
        final trimmed = raw.trim();
        if (trimmed.isEmpty) continue;
        final lower = trimmed.toLowerCase();
        if (lower == 'matching-element') continue;
        final canonical = _canonicalByLower.putIfAbsent(lower, () => trimmed);
        if (allowFreeText) {
          _phraseToCanonical.putIfAbsent(lower, () => canonical);
        }
      }
    }

    addAll(row.verbs);
    addAll(row.resources);
    addAll(row.elements);
    addAll(row.abilities);
    addAll(row.weapons);
    addAll(row.weaponTypes);
    addAll(row.champions);
    addAll(row.conditions);
    addAll(row.stats, allowFreeText: false);
  }

  List<String> _extractRowTags(SynergyRow row) {
    final tags = <String>[];
    final seen = <String>{};
    void collect(List<String> list) {
      for (final raw in list) {
        final trimmed = raw.trim();
        if (trimmed.isEmpty) continue;
        final lower = trimmed.toLowerCase();
        if (lower == 'matching-element') continue;
        final canonical = _canonicalByLower.putIfAbsent(lower, () => trimmed);
        if (seen.add(lower)) tags.add(canonical);
      }
    }

    collect(row.verbs);
    collect(row.resources);
    collect(row.elements);
    collect(row.abilities);
    collect(row.weapons);
    collect(row.weaponTypes);
    collect(row.champions);
    collect(row.conditions);
    collect(row.stats);
    return tags;
  }

  /// Tags for one inventory item by hash and/or display name.
  Set<String> matchItem({int? itemHash, String? itemName}) {
    final hits = <String>{};
    if (itemHash != null) {
      final byHash = _rowsByHash[itemHash];
      if (byHash != null) hits.addAll(byHash);
    }
    final trimmed = itemName?.trim();
    if (trimmed != null && trimmed.isNotEmpty) {
      final byExact = _rowsByNameLower[trimmed.toLowerCase()];
      if (byExact != null) hits.addAll(byExact);
      hits.addAll(matchText(trimmed));
    }
    return hits;
  }

  Set<String> matchText(String text) {
    final lower = text.toLowerCase();
    final hits = <String>{};
    for (final entry in _phraseToCanonical.entries) {
      if (_containsWordPhrase(lower, entry.key)) {
        hits.add(entry.value);
      }
    }
    for (final item in _multiWordItems) {
      if (_containsWordPhrase(lower, item.nameLower)) {
        hits.addAll(item.tags);
      }
    }
    return hits;
  }

  Set<String> matchKit(BuildSynergyProfileInput input) {
    final hits = <String>{};

    void matchHash(int? hash) {
      if (hash == null) return;
      final tags = _rowsByHash[hash];
      if (tags != null) hits.addAll(tags);
    }

    void matchName(String? raw) {
      final trimmed = raw?.trim();
      if (trimmed == null || trimmed.isEmpty) return;
      final byExact = _rowsByNameLower[trimmed.toLowerCase()];
      if (byExact != null) hits.addAll(byExact);
      hits.addAll(matchText(trimmed));
    }

    matchName(input.subclassKey);
    final kit = input.subclassKit;
    if (kit != null) {
      matchName(kit.name);
      matchName(kit.superAbility);
      matchName(kit.melee);
      matchName(kit.grenade);
      matchName(kit.classAbility);
      for (final aspect in kit.aspects) {
        matchName(aspect);
      }
      for (final fragment in kit.fragments) {
        matchName(fragment);
      }
    }
    matchHash(input.exoticArmorHash);
    matchName(input.exoticArmorName);
    matchHash(input.exoticWeaponHash);
    matchName(input.exoticWeaponName);
    for (final hash in input.modHashes) {
      matchHash(hash);
    }
    for (final name in input.modNames) {
      matchName(name);
    }
    for (final hash in input.perkHashes) {
      matchHash(hash);
    }
    for (final name in input.perkNames) {
      matchName(name);
    }
    for (final hash in input.artifactPerkHashes) {
      matchHash(hash);
    }
    for (final name in input.artifactPerkNames) {
      matchName(name);
    }
    return hits;
  }

  /// Precompute hash → tags for a candidate pool (armor or weapons).
  Map<int, Set<String>> tagsByItemHash({
    required Iterable<int> itemHashes,
    Map<int, String?> itemNamesByHash = const {},
  }) {
    final out = <int, Set<String>>{};
    for (final hash in itemHashes) {
      final tags = matchItem(
        itemHash: hash,
        itemName: itemNamesByHash[hash],
      );
      if (tags.isNotEmpty) out[hash] = tags;
    }
    return out;
  }
}

bool _containsWordPhrase(String lowerText, String lowerPhrase) {
  if (lowerPhrase.isEmpty || lowerPhrase.length > lowerText.length) {
    return false;
  }
  var offset = 0;
  while (true) {
    final idx = lowerText.indexOf(lowerPhrase, offset);
    if (idx < 0) return false;
    final startOk = idx == 0 || !_isAlnum(lowerText.codeUnitAt(idx - 1));
    final end = idx + lowerPhrase.length;
    final endOk =
        end == lowerText.length || !_isAlnum(lowerText.codeUnitAt(end));
    if (startOk && endOk) return true;
    offset = idx + 1;
  }
}

bool _isAlnum(int codeUnit) =>
    (codeUnit >= 0x30 && codeUnit <= 0x39) ||
    (codeUnit >= 0x61 && codeUnit <= 0x7A);
