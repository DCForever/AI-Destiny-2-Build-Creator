/// Synced-inventory → Optimize pool stats (BUG-022 / Daniel 2026-12-19 2:50 PM ET).
///
/// Synced `statValues` are Bungie **current** stats (mods + masterwork + tuning).
/// Daniel: "Work back to base stats, then add tuning".
///
/// Stub: returns current stats unchanged until the conversion fix lands.
library;

import 'package:destiny2_bungie/destiny2_bungie.dart';
import 'package:destiny2_domain/destiny2_domain.dart';

import '../optimizer/optimizer_candidate_map.dart';

/// Convert synced current stats into Optimize pool stats (base + tuning).
///
/// [resolvePlug] is optional local-manifest resolution only (no Bungie network).
Map<ArmorStatName, int> syncedArmorPoolStatValues({
  required Map<String, Object?>? currentStatValues,
  required List<int> plugHashes,
  required bool isMasterwork,
  PlugStatSource? Function(int hash)? resolvePlug,
}) {
  // Stub (red): leave current stats. Fix commit backs out known contributions.
  return parseArmorStatValues(currentStatValues);
}
