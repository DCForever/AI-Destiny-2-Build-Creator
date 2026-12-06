/// Synergy weapon recommendations from a partial build spec (DBD-43).
///
/// Order: (1) non-exotic weapons named by creators with the same exotic +
/// subclass whose notes/loop mention [keyword] (hold-out safe); (2) element
/// or verb match against inventory; (3) nothing. Owned inventory only by
/// default. Read-only — no equip / Bungie writes.
library;

import '../models/equipment.dart';
import 'fill_in_inventory.dart';
import 'fill_in_similar_weapon.dart';

/// One peer row for weapon derivation (matrix / mock / fixture).
class WeaponPeerCorpusEntry {
  const WeaponPeerCorpusEntry({
    required this.id,
    required this.exoticName,
    required this.subclassKey,
    this.name,
    this.loop,
    this.does,
    this.note,
    this.usesWeaponNames = const [],
  });

  final String id;
  final String exoticName;
  final String subclassKey;
  final String? name;
  final String? loop;
  final String? does;
  final String? note;

  /// Non-exotic (and exotic) weapon display names from `Uses:` / notes.
  final List<String> usesWeaponNames;
}

/// Parse `Uses: A, B, C` (or `Uses: A; B; C`) from free text.
List<String> parseWeaponUsesFromNotes(String? text) {
  if (text == null) return const [];
  final match = RegExp(
    r'Uses:\s*([^\n]+)',
    caseSensitive: false,
  ).firstMatch(text);
  if (match == null) return const [];
  final raw = match.group(1)!.trim();
  if (raw.isEmpty) return const [];
  final parts = raw.split(RegExp(r'[,;•|/]+'));
  final out = <String>[];
  final seen = <String>{};
  for (final p in parts) {
    var name = p.trim();
    // Drop trailing "Ergo Sum (trait: …)" style suffixes after first '(' .
    final paren = name.indexOf('(');
    if (paren > 0) name = name.substring(0, paren).trim();
    // Drop leading symbols / dim icons.
    name = name.replaceFirst(RegExp(r'^[^\w]+'), '').trim();
    if (name.isEmpty) continue;
    final key = name.toLowerCase();
    if (!seen.add(key)) continue;
    out.add(name);
  }
  return List<String>.unmodifiable(out);
}

/// One recommended pick for a combat weapon slot.
class WeaponRecommendationPick {
  const WeaponRecommendationPick({
    required this.item,
    required this.reason,
    required this.score,
    this.owned = true,
  });

  final FillInInventoryItem item;
  final String reason;
  final int score;
  final bool owned;
}

/// Top picks for one empty Kinetic/Energy/Power slot.
class WeaponSlotRecommendations {
  const WeaponSlotRecommendations({
    required this.slot,
    required this.picks,
  });

  final EquipmentSlot slot;
  final List<WeaponRecommendationPick> picks;
}

/// Full recommendation result.
class WeaponRecommendResult {
  const WeaponRecommendResult({
    required this.bySlot,
    required this.rule,
    required this.reason,
  });

  final List<WeaponSlotRecommendations> bySlot;
  final String rule;
  final String reason;
}

/// Recommend up to [maxPerSlot] owned non-exotic weapons per empty slot.
WeaponRecommendResult recommendWeaponsFromSpec({
  required String exoticName,
  required String subclassKey,
  required String keyword,
  required List<EquipmentSlot> emptySlots,
  required List<FillInInventoryItem> inventory,
  required List<WeaponPeerCorpusEntry> corpus,
  Set<String> excludeIds = const {},
  int maxPerSlot = 3,
  bool ownedOnly = true,
  bool nonExoticOnly = true,
}) {
  final slots = [
    for (final s in emptySlots)
      if (_isCombatWeaponSlot(s)) s,
  ];
  if (slots.isEmpty) {
    return const WeaponRecommendResult(
      bySlot: [],
      rule: 'none',
      reason: 'No empty weapon slots',
    );
  }

  final peerNames = _peerWeaponNameCounts(
    exoticName: exoticName,
    subclassKey: subclassKey,
    keyword: keyword,
    corpus: corpus,
    excludeIds: excludeIds,
  );

  final subclassDamage = fillInDamageTypeForSubclass(subclassKey);
  final key = keyword.trim().toLowerCase();
  final bySlot = <WeaponSlotRecommendations>[];
  var usedPeer = false;
  var usedVerb = false;

  for (final slot in slots) {
    final candidates = [
      for (final item in inventory)
        if (_passes(
          item,
          slot: slot,
          ownedOnly: ownedOnly,
          nonExoticOnly: nonExoticOnly,
        ))
          item,
    ];
    final scored = <WeaponRecommendationPick>[];
    for (final item in candidates) {
      final name = (item.name ?? '').trim();
      final nameKey = name.toLowerCase();
      final peerCount = peerNames[nameKey] ?? 0;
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
      final dmg = (item.damageType ?? '').trim();
      if (subclassDamage != null &&
          dmg.toLowerCase() == subclassDamage.toLowerCase()) {
        score += 40;
        reason ??=
            'Matches $subclassKey element ($subclassDamage)';
        usedVerb = true;
      }
      if (key.isNotEmpty && _itemMentionsKeyword(item, key)) {
        score += 25;
        reason ??= 'Matches keyword \'$keyword\' on weapon/perks';
        usedVerb = true;
      }
      if (score <= 0) continue;
      scored.add(
        WeaponRecommendationPick(
          item: item,
          reason: reason ?? 'Synergy match',
          score: score,
          owned: true,
        ),
      );
    }
    scored.sort((a, b) {
      final byScore = b.score.compareTo(a.score);
      if (byScore != 0) return byScore;
      final an = (a.item.name ?? '').compareTo(b.item.name ?? '');
      if (an != 0) return an;
      return a.item.instanceId.compareTo(b.item.instanceId);
    });
    bySlot.add(
      WeaponSlotRecommendations(
        slot: slot,
        picks: scored.take(maxPerSlot).toList(growable: false),
      ),
    );
  }

  if (usedPeer) {
    return WeaponRecommendResult(
      bySlot: bySlot,
      rule: 'creatorPeers',
      reason: 'Creator weapons for same exotic + subclass + keyword',
    );
  }
  if (usedVerb) {
    return WeaponRecommendResult(
      bySlot: bySlot,
      rule: 'elementOrVerb',
      reason: 'Element / keyword match on owned inventory',
    );
  }
  return WeaponRecommendResult(
    bySlot: bySlot,
    rule: 'none',
    reason: 'No weapon recommendations',
  );
}

Map<String, int> _peerWeaponNameCounts({
  required String exoticName,
  required String subclassKey,
  required String keyword,
  required List<WeaponPeerCorpusEntry> corpus,
  required Set<String> excludeIds,
}) {
  final exotic = exoticName.trim().toLowerCase();
  final subclass = subclassKey.trim().toLowerCase();
  final key = keyword.trim().toLowerCase();
  if (exotic.isEmpty || subclass.isEmpty) return const {};

  final peers = <WeaponPeerCorpusEntry>[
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
  final counts = <String, int>{};
  for (final row in pool) {
    for (final name in row.usesWeaponNames) {
      final k = name.trim().toLowerCase();
      if (k.isEmpty) continue;
      counts[k] = (counts[k] ?? 0) + 1;
    }
  }
  return counts;
}

bool _rowMentions(WeaponPeerCorpusEntry row, String key) {
  return _contains(row.name, key) ||
      _contains(row.loop, key) ||
      _contains(row.does, key) ||
      _contains(row.note, key) ||
      row.usesWeaponNames.any((n) => n.toLowerCase().contains(key));
}

bool _contains(String? hay, String key) {
  if (hay == null || hay.isEmpty || key.isEmpty) return false;
  return hay.toLowerCase().contains(key);
}

bool _itemMentionsKeyword(FillInInventoryItem item, String key) {
  if (_contains(item.name, key)) return true;
  if (_contains(item.weaponType, key)) return true;
  for (final t in item.perkTags) {
    if (t.toLowerCase().contains(key)) return true;
  }
  return false;
}

bool _isCombatWeaponSlot(EquipmentSlot slot) =>
    slot == EquipmentSlot.primary ||
    slot == EquipmentSlot.special ||
    slot == EquipmentSlot.heavy;

bool _passes(
  FillInInventoryItem item, {
  required EquipmentSlot slot,
  required bool ownedOnly,
  required bool nonExoticOnly,
}) {
  if (item.slot != slot) return false;
  if (nonExoticOnly && item.isExotic) return false;
  if (ownedOnly && item.instanceId.trim().isEmpty) return false;
  return true;
}
