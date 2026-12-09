/// Shared in-flight async load with retry when the result is not yet usable.
///
/// Concurrent callers await the same future. A failed load or a value that
/// fails [isSuccess] leaves [value] unset so a later [ensure] can try again.
class SharedRetryableLoad<T> {
  SharedRetryableLoad({required this.isSuccess});

  /// Whether [value] is ready to keep (non-empty map/list, etc.).
  final bool Function(T value) isSuccess;

  T? _value;
  Future<void>? _inFlight;

  /// Last successful value, or null when never loaded / last attempt failed.
  T? get value => _value;

  /// True while a load started by [ensure] has not finished.
  bool get isLoading => _inFlight != null;

  /// Load once, sharing the in-flight future with concurrent callers.
  Future<T?> ensure(Future<T> Function() load) async {
    final current = _value;
    if (current != null && isSuccess(current)) return current;

    final existing = _inFlight;
    if (existing != null) {
      await existing;
      return _value;
    }

    late final Future<void> future;
    future = () async {
      try {
        final loaded = await load();
        if (isSuccess(loaded)) {
          _value = loaded;
        }
      } catch (_) {
        // Leave unset so a later Apply can retry.
      }
    }();

    _inFlight = future;
    try {
      await future;
    } finally {
      if (identical(_inFlight, future)) {
        _inFlight = null;
      }
    }
    return _value;
  }
}
