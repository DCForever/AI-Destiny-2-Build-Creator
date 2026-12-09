import 'package:destiny2_app/destiny2_app.dart';
import 'package:destiny2_domain/destiny2_domain.dart';
import 'package:destiny2_manifest/destiny2_manifest.dart';
import 'package:destiny2_ui_flutter/destiny2_ui_flutter.dart';

/// One owned-armor aggregate row for the new-UI Catalog table.
///
/// Live [newUiCatalogRowFromItem] sets [topStat] to `—`: [CatalogItem] aggregates
/// have no per-piece armor boards (those live on instance projections only), so
/// we do not invent stats. Goldens use the same mapping.
class NewUiCatalogOwnedRow {
  const NewUiCatalogOwnedRow({
    required this.hash,
    required this.itemName,
    required this.slot,
    required this.setName,
    required this.topStat,
    required this.ownedCount,
    this.isExotic = false,
    this.element,
    this.classType,
    this.linkedSynergyIds = const [],
  });

  final int hash;
  final String itemName;
  final String slot;
  final String setName;
  final String topStat;
  final int ownedCount;
  final bool isExotic;
  final String? element;
  final String? classType;
  final List<String> linkedSynergyIds;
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
    setName: newUiSetNameFromItem(item),
    topStat: '—',
    ownedCount: item.ownedCount,
    isExotic: item.isExotic,
    element: item.element,
    classType: item.classType,
    linkedSynergyIds: item.linkedSynergyIds,
  );
}

/// Set label for chips / rail: paren suffix, else frame, else Exotic.
String newUiSetNameFromItem(CatalogItem item) {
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

/// Apply set facet + client-style criteria to owned rows (new-UI table).
List<NewUiCatalogOwnedRow> filterNewUiCatalogRows({
  required List<NewUiCatalogOwnedRow> rows,
  required FacetFilter setFacet,
  required String query,
  FacetFilter slots = const FacetFilter(),
  FacetFilter elements = const FacetFilter(),
  FacetFilter classNames = const FacetFilter(),
  FacetFilter synergies = const FacetFilter(),
  bool? exotic,
}) {
  final q = query.trim().toLowerCase();
  final slotF = normalizeFacet(slots);
  final elementF = normalizeFacet(elements);
  final classF = normalizeFacet(classNames);
  final synergyF = normalizeFacet(synergies);
  final setF = normalizeFacet(setFacet);
  return [
    for (final row in rows)
      if (_rowMatches(
        row,
        setFacet: setF,
        queryLower: q,
        slots: slotF,
        elements: elementF,
        classNames: classF,
        synergies: synergyF,
        exotic: exotic,
      ))
        row,
  ];
}

bool _rowMatches(
  NewUiCatalogOwnedRow row, {
  required FacetFilter setFacet,
  required String queryLower,
  required FacetFilter slots,
  required FacetFilter elements,
  required FacetFilter classNames,
  required FacetFilter synergies,
  required bool? exotic,
}) {
  if (queryLower.isNotEmpty) {
    final hay = '${row.itemName} ${row.setName} ${row.slot}'.toLowerCase();
    if (!hay.contains(queryLower)) return false;
  }
  if (exotic == true && !row.isExotic) return false;
  if (exotic == false && row.isExotic) return false;
  if (!_matchesScalarFacet(slots, row.slot)) return false;
  if (!_matchesScalarFacet(elements, row.element ?? '')) return false;
  if (!_matchesScalarFacet(classNames, row.classType ?? '')) return false;
  if (!_matchesSynergyFacet(synergies, row.linkedSynergyIds)) return false;
  return _matchesSetFacet(setFacet, row);
}

bool _matchesScalarFacet(FacetFilter facet, String value) {
  if (isFacetEmpty(facet)) return true;
  final v = value.trim();
  if (v.isEmpty) {
    return facet.include.isEmpty;
  }
  for (final ex in facet.exclude) {
    if (v == ex) return false;
  }
  if (facet.include.isEmpty) return true;
  return facet.include.contains(v);
}

bool _matchesSynergyFacet(FacetFilter facet, List<String> linked) {
  if (isFacetEmpty(facet)) return true;
  final set = linked.toSet();
  for (final id in facet.exclude) {
    if (set.contains(id)) return false;
  }
  if (facet.include.isEmpty) return true;
  return facet.include.any(set.contains);
}

bool _matchesSetFacet(FacetFilter setFacet, NewUiCatalogOwnedRow row) {
  if (isFacetEmpty(setFacet)) return true;
  final set = row.setName.trim();
  if (set.isNotEmpty && setFacet.exclude.contains(set)) return false;
  if (row.isExotic && setFacet.exclude.contains('Exotic')) return false;
  if (setFacet.include.isEmpty) return true;
  if (set.isNotEmpty && setFacet.include.contains(set)) return true;
  if (row.isExotic && setFacet.include.contains('Exotic')) return true;
  return false;
}

/// Match count for one saved collection against owned-armor aggregates.
int newUiCollectionMatchCount({
  required List<NewUiCatalogOwnedRow> ownedArmorRows,
  required CatalogFilterCollection collection,
}) {
  final client = catalogClientFiltersFromCollection(collection);
  return filterNewUiCatalogRows(
    rows: ownedArmorRows,
    setFacet: normalizeFacet(client.archetypes),
    query: client.query ?? '',
    slots: normalizeFacet(client.slots),
    elements: normalizeFacet(client.elements),
    classNames: normalizeFacet(client.classNames),
    synergies: client.synergies ?? const FacetFilter(),
    exotic: client.exotic,
  ).length;
}
