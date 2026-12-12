import '../../src/catalog/catalog_item.dart';
import '../types/records.dart';

typedef OfflineCatalogNativeLoad = ({
  List<CatalogItem> items,
  Map<int, List<WeaponPerkColumn>> perkColumnsByHash,
  Map<String, int> storeCounts,
});

const bool supportsNativeOfflineCatalogLoad = false;

Future<OfflineCatalogNativeLoad> loadOfflineCatalogNative({
  required String basePath,
  required String version,
}) {
  return Future.error(
    UnsupportedError(
      'Native offline catalog loading requires dart:io. '
      'Web hosts use prebuilt entity bundles (DART-044).',
    ),
  );
}
