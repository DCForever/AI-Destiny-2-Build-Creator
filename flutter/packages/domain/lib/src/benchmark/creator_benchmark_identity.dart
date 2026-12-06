/// Canonical exotic / set-piece identity for creator benchmarks (DBD-35).
///
/// Armor exotics (and some set pieces) have multiple Manifest item hashes
/// across reissues / tiers. Matching by a single hash falsely reports
/// "missing" when the guardian owns another hash of the same item.
library;

/// Canonical exotic key: lowercased display name + Bungie classType.
String exoticIdentityKey({
  required String displayName,
  required int classType,
}) {
  return '${displayName.trim().toLowerCase()}\u0000$classType';
}

/// Index of exotic item hashes that share a display name + class.
class ExoticIdentityIndex {
  ExoticIdentityIndex._(this.hashToKey, this.keyToHashes);

  /// Build from Manifest rows: `(itemHash, displayName, classType)`.
  factory ExoticIdentityIndex.fromEntries(
    Iterable<(int hash, String displayName, int classType)> entries,
  ) {
    final hashToKey = <int, String>{};
    final keyToHashes = <String, Set<int>>{};
    for (final e in entries) {
      final name = e.$2.trim();
      if (name.isEmpty) continue;
      final key = exoticIdentityKey(displayName: name, classType: e.$3);
      hashToKey[e.$1] = key;
      keyToHashes.putIfAbsent(key, () => <int>{}).add(e.$1);
    }
    return ExoticIdentityIndex._(hashToKey, keyToHashes);
  }

  final Map<int, String> hashToKey;
  final Map<String, Set<int>> keyToHashes;

  /// All hashes equivalent to [hash] (includes [hash] when known or alone).
  Set<int> equivalents(int hash) {
    final key = hashToKey[hash];
    if (key == null) return {hash};
    return Set<int>.from(keyToHashes[key] ?? {hash});
  }

  bool sameExotic(int a, int b) {
    if (a == b) return true;
    final ka = hashToKey[a];
    final kb = hashToKey[b];
    if (ka == null || kb == null) return false;
    return ka == kb;
  }
}

/// Expand setItems hash→setName so reissued armor of the same piece name+class
/// inherits the set family (canonical set, not a single hash).
Map<int, String> expandSetBonusKeyByItemHash({
  required Map<int, String> setItemsHashToSetName,
  required Iterable<(int hash, String displayName, int classType)> armorItems,
}) {
  final hashToNameClass = <int, String>{};
  for (final e in armorItems) {
    final name = e.$2.trim();
    if (name.isEmpty) continue;
    hashToNameClass[e.$1] =
        exoticIdentityKey(displayName: name, classType: e.$3);
  }

  final nameClassToSet = <String, String>{};
  for (final e in setItemsHashToSetName.entries) {
    final nc = hashToNameClass[e.key];
    if (nc == null) continue;
    nameClassToSet.putIfAbsent(nc, () => e.value);
  }

  final out = Map<int, String>.from(setItemsHashToSetName);
  for (final e in armorItems) {
    if (out.containsKey(e.$1)) continue;
    final nc = hashToNameClass[e.$1];
    if (nc == null) continue;
    final setName = nameClassToSet[nc];
    if (setName != null) out[e.$1] = setName;
  }
  return out;
}
