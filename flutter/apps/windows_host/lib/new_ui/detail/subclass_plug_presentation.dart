import 'package:destiny2_domain/destiny2_domain.dart';
import 'package:destiny2_manifest/destiny2_manifest.dart';

/// Icon path + one-line Bungie description for a subclass plug.
///
/// Never invents copy: empty [description] means the UI keeps name-only text.
class SubclassPlugPresentation {
  const SubclassPlugPresentation({
    required this.name,
    this.iconPath,
    this.description = '',
  });

  final String name;
  final String? iconPath;
  final String description;
}

/// Name-only presentations for tests / callers without catalog resolution.
List<SubclassPlugPresentation> subclassPlugsFromNames(Iterable<String> names) {
  return [
    for (final n in names)
      if (n.trim().isNotEmpty) SubclassPlugPresentation(name: n.trim()),
  ];
}

/// Resolve ability / aspect / fragment presentations from DIM plugs + catalog.
///
/// Icon order: plug hash → catalog name (preferStore) → any catalog name.
/// Description order: non-empty DIM plug description → catalog description →
/// empty (caller falls back to existing text).
List<SubclassPlugPresentation> resolveSubclassPlugPresentations({
  required List<String> names,
  List<CachedDimNamedHash> dimPlugs = const [],
  Iterable<CatalogItem> catalogItems = const [],
  String? preferStore,
}) {
  final byHash = <int, CatalogItem>{
    for (final i in catalogItems) i.hash: i,
  };
  final dimByName = <String, CachedDimNamedHash>{};
  for (final p in dimPlugs) {
    final key = p.name.trim().toLowerCase();
    if (key.isEmpty) continue;
    dimByName.putIfAbsent(key, () => p);
  }

  return [
    for (final raw in names)
      if (raw.trim().isNotEmpty)
        _resolveOne(
          name: raw.trim(),
          dim: dimByName[raw.trim().toLowerCase()],
          byHash: byHash,
          catalogItems: catalogItems,
          preferStore: preferStore,
        ),
  ];
}

SubclassPlugPresentation _resolveOne({
  required String name,
  required CachedDimNamedHash? dim,
  required Map<int, CatalogItem> byHash,
  required Iterable<CatalogItem> catalogItems,
  required String? preferStore,
}) {
  final hash = dim?.hash;
  final fromHash = _iconFromHash(byHash, hash);
  final icon = fromHash ??
      _iconFromName(catalogItems, name, preferStore: preferStore) ??
      _iconFromName(catalogItems, name);

  final dimDesc = oneLineManifestDescription(dim?.description);
  final catalogDesc = oneLineManifestDescription(
    _descriptionFromHash(byHash, hash) ??
        _descriptionFromName(catalogItems, name, preferStore: preferStore),
  );
  final description = dimDesc.isNotEmpty ? dimDesc : catalogDesc;

  return SubclassPlugPresentation(
    name: name,
    iconPath: icon,
    description: description,
  );
}

String? _iconFromHash(Map<int, CatalogItem> byHash, int? hash) {
  if (hash == null || hash == 0) return null;
  final icon = byHash[hash]?.icon?.trim();
  if (icon == null || icon.isEmpty) return null;
  return icon;
}

String? _iconFromName(
  Iterable<CatalogItem> items,
  String? name, {
  String? preferStore,
}) {
  final key = name?.trim().toLowerCase();
  if (key == null || key.isEmpty) return null;
  String? fallback;
  for (final item in items) {
    if (item.name.trim().toLowerCase() != key) continue;
    final icon = item.icon?.trim();
    if (icon == null || icon.isEmpty) continue;
    if (preferStore != null &&
        (item.sourceStore ?? '').toLowerCase() == preferStore.toLowerCase()) {
      return icon;
    }
    fallback ??= icon;
  }
  return fallback;
}

String? _descriptionFromHash(Map<int, CatalogItem> byHash, int? hash) {
  if (hash == null || hash == 0) return null;
  final d = byHash[hash]?.description?.trim();
  if (d == null || d.isEmpty) return null;
  return d;
}

String? _descriptionFromName(
  Iterable<CatalogItem> items,
  String? name, {
  String? preferStore,
}) {
  final key = name?.trim().toLowerCase();
  if (key == null || key.isEmpty) return null;
  String? fallback;
  for (final item in items) {
    if (item.name.trim().toLowerCase() != key) continue;
    final d = item.description?.trim();
    if (d == null || d.isEmpty) continue;
    if (preferStore != null &&
        (item.sourceStore ?? '').toLowerCase() == preferStore.toLowerCase()) {
      return d;
    }
    fallback ??= d;
  }
  return fallback;
}

/// Collapse manifest tooltip text to a single display line (no invented copy).
String oneLineManifestDescription(String? raw) {
  if (raw == null) return '';
  var s = raw.replaceAll(RegExp(r'<[^>]*>'), ' ');
  s = s.replaceAll(RegExp(r'[\r\n\t]+'), ' ');
  s = s.replaceAll(RegExp(r'\s+'), ' ').trim();
  return s;
}
