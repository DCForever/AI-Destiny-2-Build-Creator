import 'package:destiny2_manifest/destiny2_manifest.dart';
import 'package:destiny2_ui_flutter/destiny2_ui_flutter.dart';

/// One owned-armor aggregate row for the new-UI Catalog table.
///
/// Synthetic goldens supply [setName] / [topStat] explicitly. Live mapping
/// never invents instance IDs; unknown set/top-stat become em dashes.
class NewUiCatalogOwnedRow {
  const NewUiCatalogOwnedRow({
    required this.hash,
    required this.itemName,
    required this.slot,
    required this.setName,
    required this.topStat,
    required this.ownedCount,
    this.isExotic = false,
  });

  final int hash;
  final String itemName;
  final String slot;
  final String setName;
  final String topStat;
  final int ownedCount;
  final bool isExotic;
}

/// Rail row for a saved filter collection (filters only — never inventory).
class NewUiCatalogCollectionRow {
  const NewUiCatalogCollectionRow({
    required this.id,
    required this.name,
    required this.summary,
    required this.matchCount,
  });

  final String id;
  final String name;
  final String summary;
  final int matchCount;

  factory NewUiCatalogCollectionRow.fromItem(
    CatalogFilterCollectionItem item, {
    int matchCount = 0,
  }) {
    return NewUiCatalogCollectionRow(
      id: item.id,
      name: item.name,
      summary: item.summary,
      matchCount: matchCount,
    );
  }
}

/// Map a catalog definition to a new-UI owned row (aggregates only).
NewUiCatalogOwnedRow newUiCatalogRowFromItem(CatalogItem item) {
  return NewUiCatalogOwnedRow(
    hash: item.hash,
    itemName: item.name,
    slot: (item.slot ?? '').trim().isEmpty ? '—' : item.slot!.trim(),
    setName: _setNameFromItem(item),
    topStat: '—',
    ownedCount: item.ownedCount,
    isExotic: item.isExotic,
  );
}

String _setNameFromItem(CatalogItem item) {
  final paren = RegExp(r'\(([^)]+)\)\s*$').firstMatch(item.name);
  if (paren != null) {
    final inner = paren.group(1)!.trim();
    if (inner.isNotEmpty) return inner;
  }
  final frame = item.frame?.trim();
  if (frame != null && frame.isNotEmpty) return frame;
  if (item.isExotic) return 'Exotic';
  return '—';
}

/// Distinct chip labels for the owned table (sets + Exotic when present).
List<String> newUiCatalogChipLabels(Iterable<NewUiCatalogOwnedRow> rows) {
  final sets = <String>{};
  var hasExotic = false;
  for (final row in rows) {
    if (row.isExotic) hasExotic = true;
    final set = row.setName.trim();
    if (set.isNotEmpty && set != '—' && set != 'Exotic') {
      sets.add(set);
    }
  }
  final labels = sets.toList()..sort();
  if (hasExotic) labels.add('Exotic');
  return labels;
}

/// Apply set/exotic facet + free-text to owned rows.
List<NewUiCatalogOwnedRow> filterNewUiCatalogRows({
  required List<NewUiCatalogOwnedRow> rows,
  required FacetFilter setFacet,
  required String query,
}) {
  final q = query.trim().toLowerCase();
  return [
    for (final row in rows)
      if (_rowMatches(row, setFacet: setFacet, queryLower: q)) row,
  ];
}

bool _rowMatches(
  NewUiCatalogOwnedRow row, {
  required FacetFilter setFacet,
  required String queryLower,
}) {
  if (queryLower.isNotEmpty) {
    final hay = '${row.itemName} ${row.setName} ${row.slot}'.toLowerCase();
    if (!hay.contains(queryLower)) return false;
  }
  if (isFacetEmpty(setFacet)) return true;
  final set = row.setName.trim();
  if (set.isNotEmpty && setFacet.exclude.contains(set)) return false;
  if (row.isExotic && setFacet.exclude.contains('Exotic')) return false;
  if (setFacet.include.isEmpty) return true;
  if (set.isNotEmpty && setFacet.include.contains(set)) return true;
  if (row.isExotic && setFacet.include.contains('Exotic')) return true;
  return false;
}
