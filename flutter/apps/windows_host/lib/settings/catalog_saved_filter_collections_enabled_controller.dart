import 'package:destiny2_storage/destiny2_storage.dart';
import 'package:flutter/foundation.dart';

/// Settings gate for Catalog saved filter collections (default OFF).
class CatalogSavedFilterCollectionsEnabledController extends ChangeNotifier {
  CatalogSavedFilterCollectionsEnabledController({
    required StorageRoot storageRoot,
    CatalogSavedFilterCollectionsEnabledSettingStore? store,
  }) : _store = store ??
            CatalogSavedFilterCollectionsEnabledSetting(root: storageRoot) {
    _load();
  }

  final CatalogSavedFilterCollectionsEnabledSettingStore _store;

  var _enabled = kCatalogSavedFilterCollectionsEnabledDefault;
  var _loading = true;
  String? _error;

  bool get enabled => _enabled;
  bool get loading => _loading;
  String? get error => _error;

  Future<void> _load() async {
    try {
      final value = await _store.load();
      _enabled = value;
      _error = null;
    } catch (e) {
      _enabled = kCatalogSavedFilterCollectionsEnabledDefault;
      _error = '$e';
    } finally {
      _loading = false;
      notifyListeners();
    }
  }

  Future<void> setEnabled(bool value) async {
    _error = null;
    try {
      await _store.save(value);
      _enabled = value;
      notifyListeners();
    } catch (e) {
      _error = '$e';
      notifyListeners();
      rethrow;
    }
  }
}
