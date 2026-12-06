/// Synergy bonus scoring for armor/weapon optimizer ranking (DBD-42).
///
/// Uses [kSynergyOriginWeights] via the build profile's per-tag weights.
/// Toggle-OFF callers never construct a [SynergyRankingContext].
library;

import '../models/optimizer.dart';
import '../synergy_profile/synergy_profile.dart';

/// User-visible note when synergy ranking was requested but data is missing.
const String kSynergyDataUnavailableNote = 'synergy data unavailable';

/// Serializable ranking context for synergy-aware sort (isolate-safe maps).
///
/// [tagWeights] keys are lowercased profile tags → origin weight.
/// [itemTagsByHash] maps candidate itemHash → tags from the coverage table.
class SynergyRankingContext {
  const SynergyRankingContext({
    required this.tagWeights,
    required this.itemTagsByHash,
  });

  /// Empty context → fail-closed (stat-only order).
  const SynergyRankingContext.empty()
      : tagWeights = const <String, int>{},
        itemTagsByHash = const <int, List<String>>{};

  factory SynergyRankingContext.fromProfile({
    required BuildSynergyProfile profile,
    required Map<int, Set<String>> itemTagsByHash,
  }) {
    if (profile.isEmpty) return const SynergyRankingContext.empty();
    return SynergyRankingContext(
      tagWeights: {
        for (final t in profile.tags) t.tag.toLowerCase(): t.weight,
      },
      itemTagsByHash: {
        for (final e in itemTagsByHash.entries)
          if (e.value.isNotEmpty) e.key: e.value.toList(growable: false),
      },
    );
  }

  final Map<String, int> tagWeights;
  final Map<int, List<String>> itemTagsByHash;

  bool get isEmpty => tagWeights.isEmpty;
  bool get isNotEmpty => tagWeights.isNotEmpty;
}

/// Sum of profile weights for unique tags shared with [candidateTags].
int synergyBonusForTags({
  required Map<String, int> tagWeights,
  required Iterable<String> candidateTags,
}) {
  if (tagWeights.isEmpty) return 0;
  var bonus = 0;
  final seen = <String>{};
  for (final raw in candidateTags) {
    final key = raw.trim().toLowerCase();
    if (key.isEmpty || !seen.add(key)) continue;
    final weight = tagWeights[key];
    if (weight != null) bonus += weight;
  }
  return bonus;
}

/// Synergy bonus for an armor kit from per-piece coverage tags.
int synergyBonusForArmorCombination({
  required SynergyRankingContext context,
  required ArmorCombination combination,
}) {
  if (context.isEmpty) return 0;
  final tags = <String>{};
  for (final piece in combination.pieces) {
    final pieceTags = context.itemTagsByHash[piece.itemHash];
    if (pieceTags == null) continue;
    tags.addAll(pieceTags);
  }
  return synergyBonusForTags(
    tagWeights: context.tagWeights,
    candidateTags: tags,
  );
}

/// Synergy bonus for one weapon inventory item (hash tags + optional perk text).
int synergyBonusForWeaponItem({
  required SynergyRankingContext context,
  required int itemHash,
  Iterable<String> extraTags = const [],
}) {
  if (context.isEmpty) return 0;
  final tags = <String>{
    ...?context.itemTagsByHash[itemHash],
    ...extraTags,
  };
  return synergyBonusForTags(
    tagWeights: context.tagWeights,
    candidateTags: tags,
  );
}

/// Deterministic identity tie-break: slot order → itemHash → instanceId.
int compareArmorCombinationIdentity(
  ArmorCombination a,
  ArmorCombination b,
) {
  final n = a.pieces.length < b.pieces.length ? a.pieces.length : b.pieces.length;
  for (var i = 0; i < n; i++) {
    final ap = a.pieces[i];
    final bp = b.pieces[i];
    final bySlot = ap.slot.wireName.compareTo(bp.slot.wireName);
    if (bySlot != 0) return bySlot;
    final byHash = ap.itemHash.compareTo(bp.itemHash);
    if (byHash != 0) return byHash;
    final byId = ap.instanceId.compareTo(bp.instanceId);
    if (byId != 0) return byId;
  }
  return a.pieces.length.compareTo(b.pieces.length);
}
