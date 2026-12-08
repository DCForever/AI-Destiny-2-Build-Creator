import '../../builds_mock/builds_mock_models.dart';

/// Map key for [setBonusDescriptionFor]: lowercased set name + `|` + pieces.
String setBonusDescriptionKey(String setName, int pieces) =>
    '${setName.trim().toLowerCase()}|$pieces';

/// Catalog perk description for [bonus], or null when missing / blank.
///
/// Never invents text — empty or absent map entries return null so the card
/// stays name-only.
String? setBonusDescriptionFor({
  required MockSetBonus bonus,
  required Map<String, String> descriptionsBySetAndPieces,
}) {
  final raw = descriptionsBySetAndPieces[
      setBonusDescriptionKey(bonus.setName, bonus.pieces)];
  if (raw == null) return null;
  final trimmed = raw.trim();
  return trimmed.isEmpty ? null : trimmed;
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
