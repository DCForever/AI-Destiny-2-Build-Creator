import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'storage_root.dart';

/// Soft cap for `{StorageRoot}/settings/bulk_fill_in_enabled.txt` reads.
const int kBulkFillInEnabledSettingMaxBytes = 8 * 1024;

/// Thrown when the Bulk Fill In enabled setting cannot be read safely.
class BulkFillInEnabledSettingException implements Exception {
  BulkFillInEnabledSettingException(this.message);

  final String message;

  @override
  String toString() => message;
}

/// Load/save contract for the Bulk Fill In feature gate (default OFF).
abstract class BulkFillInEnabledSettingStore {
  String get settingPath;

  /// `true` / `false`; missing or blank file → `false` (default OFF).
  Future<bool> load();

  Future<void> save(bool enabled);
}

/// App-private persistence for the Bulk Fill In Settings gate.
///
/// Writes only `{StorageRoot}/settings/bulk_fill_in_enabled.txt` via a `.tmp`
/// sibling + rename. Contents are a single line `1` (on) or `0` (off).
/// Missing file means OFF. Never touches builds, Fill In plans, or credentials.
class BulkFillInEnabledSetting implements BulkFillInEnabledSettingStore {
  BulkFillInEnabledSetting({
    required StorageRoot root,
    this.maxBytes = kBulkFillInEnabledSettingMaxBytes,
    this.beforeRename,
  }) : _root = root;

  final StorageRoot _root;

  /// Size cap checked against file length before reading bytes.
  final int maxBytes;

  /// Test hook: invoked after the `.tmp` is flushed, before rename.
  final Future<void> Function()? beforeRename;

  @override
  String get settingPath => _root.bulkFillInEnabledSettingPath;

  String get _tempPath => '$settingPath.tmp';

  /// Load enabled flag. Missing / blank / unrecognized → `false` (default OFF).
  @override
  Future<bool> load() async {
    final file = File(settingPath);
    if (!await file.exists()) return false;
    final text = utf8.decode(await _readCappedBytes(file));
    final firstLine = _firstLine(text).trim();
    if (firstLine.isEmpty) return false;
    if (firstLine == '1') return true;
    if (firstLine == '0') return false;
    return false;
  }

  /// Persist [enabled] as `1` / `0` via atomic `.tmp` + rename.
  @override
  Future<void> save(bool enabled) async {
    await Directory(_root.settingsDir).create(recursive: true);
    final tmp = File(_tempPath);
    final bytes = Uint8List.fromList(utf8.encode(enabled ? '1' : '0'));
    final handle = await tmp.open(mode: FileMode.write);
    try {
      await handle.writeFrom(bytes);
      await handle.flush();
    } finally {
      await handle.close();
    }
    try {
      final hook = beforeRename;
      if (hook != null) await hook();
      await tmp.rename(settingPath);
    } catch (_) {
      if (await tmp.exists()) {
        await tmp.delete();
      }
      rethrow;
    }
  }

  Future<Uint8List> _readCappedBytes(File file) async {
    if (maxBytes < 1) {
      throw ArgumentError.value(maxBytes, 'maxBytes', 'must be >= 1');
    }
    final handle = await file.open(mode: FileMode.read);
    try {
      final length = await handle.length();
      if (length > maxBytes) {
        throw BulkFillInEnabledSettingException(
          'file exceeds size limit ($length > $maxBytes bytes)',
        );
      }
      if (length == 0) return Uint8List(0);
      return await handle.read(length);
    } finally {
      await handle.close();
    }
  }

  static String _firstLine(String text) {
    final normalized = text.replaceAll('\r\n', '\n').replaceAll('\r', '\n');
    final newline = normalized.indexOf('\n');
    if (newline < 0) return normalized;
    return normalized.substring(0, newline);
  }
}
