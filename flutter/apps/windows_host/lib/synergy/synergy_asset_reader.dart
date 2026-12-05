import 'package:flutter/services.dart' show rootBundle;

/// Flutter asset reader for bundled synergy CSV/JSON (read-only).
///
/// Pass to domain `LazySynergyAssets`. Never writes; never parses at import
/// time — the caller must invoke load methods explicitly.
Future<String> readBundledSynergyAsset(String assetKey) {
  return rootBundle.loadString(assetKey);
}
