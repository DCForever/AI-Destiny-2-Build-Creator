import '../../builds_mock/builds_mock_models.dart';

/// Map key for [setBonusDescriptionFor]: lowercased set name + `|` + pieces.
///
/// Catalog rows only store 2pc / 4pc text. Use [catalogPiecesBucket] so a
/// 2pc bonus stored with pieces 3 (optimizer clamp) still hits the 2pc key.
String setBonusDescriptionKey(String setName, int pieces) =>
    '${setName.trim().toLowerCase()}|${catalogPiecesBucket(pieces)}';

/// Collapse piece counts onto catalog tiers: 2–3 → 2, ≥4 → 4.
///
/// [mockSetBonusesFromCombination] stores non-4pc actives as
/// `pieceCount.clamp(2, 3)` while [tier] stays `2pc`.
int catalogPiecesBucket(int pieces) {
  if (pieces >= 4) return 4;
  if (pieces >= 2) return 2;
  return pieces;
}

/// Catalog perk description for [bonus], or null when missing / blank.
///
/// Never invents text — empty or absent map entries return null so the card
/// stays name-only. Prefers [MockSetBonus.tier] when it is `2pc`/`4pc`, else
/// buckets [MockSetBonus.pieces].
String? setBonusDescriptionFor({
  required MockSetBonus bonus,
  required Map<String, String> descriptionsBySetAndPieces,
}) {
  final keyPieces = _lookupPieces(bonus);
  if (keyPieces < 2) return null;
  final raw = descriptionsBySetAndPieces[
      setBonusDescriptionKey(bonus.setName, keyPieces)];
  if (raw == null) return null;
  final trimmed = raw.trim();
  return trimmed.isEmpty ? null : trimmed;
}

int _lookupPieces(MockSetBonus bonus) {
  final tier = bonus.tier.trim().toLowerCase();
  if (tier == '4pc') return 4;
  if (tier == '2pc') return 2;
  return catalogPiecesBucket(bonus.pieces);
}

/// Build description map from catalog family 2pc/4pc perk text.
///
/// Keys use [setBonusDescriptionKey]. Blank descriptions are omitted.
Map<String, String> setBonusDescriptionsFromFamilyRows({
  required Iterable<({String name, String twoPcDescription, String fourPcDescription})>
      families,
}) {
  final out = <String, String>{};
  for (final f in families) {
    final name = f.name.trim();
    if (name.isEmpty) continue;
    final two = f.twoPcDescription.trim();
    final four = f.fourPcDescription.trim();
    if (two.isNotEmpty) {
      out[setBonusDescriptionKey(name, 2)] = two;
    }
    if (four.isNotEmpty) {
      out[setBonusDescriptionKey(name, 4)] = four;
    }
  }
  return Map<String, String>.unmodifiable(out);
}
