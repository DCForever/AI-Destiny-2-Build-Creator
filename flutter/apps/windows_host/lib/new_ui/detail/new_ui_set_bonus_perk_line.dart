import 'package:destiny2_domain/destiny2_domain.dart';

/// Catalog 2pc / 4pc perk titles for one set-bonus family (lowercased key).
///
/// Blank names are omitted at join time — never invent titles.
class SetBonusCatalogPerkNames {
  const SetBonusCatalogPerkNames({
    this.twoPcName = '',
    this.fourPcName = '',
  });

  final String twoPcName;
  final String fourPcName;

  bool get hasAnyName =>
      twoPcName.trim().isNotEmpty || fourPcName.trim().isNotEmpty;
}

/// Build perk-name map from catalog family rows (name + 2pc/4pc titles).
Map<String, SetBonusCatalogPerkNames> setBonusPerkNamesFromFamilies({
  required Iterable<({String name, String twoPcName, String fourPcName})>
      families,
}) {
  final out = <String, SetBonusCatalogPerkNames>{};
  for (final f in families) {
    final key = f.name.trim().toLowerCase();
    if (key.isEmpty) continue;
    final two = f.twoPcName.trim();
    final four = f.fourPcName.trim();
    if (two.isEmpty && four.isEmpty) continue;
    out.putIfAbsent(
      key,
      () => SetBonusCatalogPerkNames(twoPcName: two, fourPcName: four),
    );
  }
  return Map<String, SetBonusCatalogPerkNames>.unmodifiable(out);
}

/// Join catalog perk titles for an optimize result's active set bonuses.
///
/// Active 4pc → 2pc name + 4pc name. Active 2pc only → 2pc name. Missing
/// catalog names are skipped. Joined with ` + `.
String perkLineForSetBonusSummary({
  required List<SetBonusSummaryEntry> summary,
  required Map<String, SetBonusCatalogPerkNames> perkNamesByLowerKey,
}) {
  if (summary.isEmpty || perkNamesByLowerKey.isEmpty) return '';
  final parts = <String>[];
  for (final e in summary) {
    final key = e.setBonusKey.trim().toLowerCase();
    if (key.isEmpty) continue;
    final names = perkNamesByLowerKey[key];
    if (names == null) continue;
    if (e.active4pc) {
      final two = names.twoPcName.trim();
      final four = names.fourPcName.trim();
      if (two.isNotEmpty) parts.add(two);
      if (four.isNotEmpty) parts.add(four);
    } else if (e.active2pc) {
      final two = names.twoPcName.trim();
      if (two.isNotEmpty) parts.add(two);
    }
  }
  return parts.join(' + ');
}
