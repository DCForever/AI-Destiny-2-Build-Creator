import 'package:destiny2_storage/destiny2_storage.dart';
import 'package:flutter/foundation.dart';

/// Settings gate for Bulk Fill In (default OFF).
class BulkFillInEnabledController extends ChangeNotifier {
  BulkFillInEnabledController({
    required StorageRoot storageRoot,
    BulkFillInEnabledSettingStore? store,
  }) : _store = store ?? BulkFillInEnabledSetting(root: storageRoot) {
    _load();
  }

  final BulkFillInEnabledSettingStore _store;

  var _enabled = false;
  var _loading = true;
  String? _error;
  bool _disposed = false;

  bool get enabled => _enabled;
  bool get loading => _loading;
  String? get error => _error;

  Future<void> _load() async {
    try {
      final value = await _store.load();
      _enabled = value;
      _error = null;
    } catch (e) {
      _enabled = false;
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

  void _safeNotify() {
    if (!_disposed) super.notifyListeners();
  }

  @override
  void notifyListeners() => _safeNotify();

  @override
  void dispose() {
    _disposed = true;
    super.dispose();
  }
}
