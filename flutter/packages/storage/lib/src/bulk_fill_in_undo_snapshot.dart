import 'dart:io';
import 'dart:typed_data';

import 'storage_root.dart';

/// Soft cap for one build snapshot blob under the bulk undo folder.
const int kBulkFillInBuildSnapshotMaxBytes = 256 * 1024;

/// Soft cap for the copied `missing_by_build.json` inside the undo folder.
const int kBulkFillInMissingSnapshotMaxBytes = 1 * 1024 * 1024;

/// Thrown when the Bulk Fill In undo snapshot cannot be read or written safely.
class BulkFillInUndoSnapshotException implements Exception {
  BulkFillInUndoSnapshotException(this.message);

  final String message;

  @override
  String toString() => message;
}

/// Disk snapshot taken before a bulk Fill In write pass.
///
/// Layout under `{StorageRoot}/fill_in/bulk_undo_snapshot/`:
/// - `missing_by_build.json` — copy of the live Fill In plans file (may be
///   absent when no plans existed yet)
/// - `builds/<buildId>.json` — opaque per-build app-copy blobs (host encodes)
///
/// Restore replaces the live `missing_by_build.json` and returns the build
/// blobs for the host to rehydrate. Never calls Bungie; never deletes user
/// matrix files.
class BulkFillInUndoSnapshotStore {
  BulkFillInUndoSnapshotStore({
    required StorageRoot root,
    this.buildMaxBytes = kBulkFillInBuildSnapshotMaxBytes,
    this.missingMaxBytes = kBulkFillInMissingSnapshotMaxBytes,
    this.beforeRename,
  }) : _root = root;

  final StorageRoot _root;

  final int buildMaxBytes;
  final int missingMaxBytes;

  /// Test hook after `.tmp` flush, before rename (atomic writers).
  final Future<void> Function()? beforeRename;

  String get snapshotDir => _root.bulkFillInUndoSnapshotDir;

  String get missingSnapshotPath =>
      _root.bulkFillInUndoMissingByBuildSnapshotPath;

  String get buildsDir => _root.bulkFillInUndoBuildsDir;

  String buildSnapshotPath(String buildId) =>
      _root.bulkFillInUndoBuildSnapshotPath(buildId);

  /// True when a prior bulk snapshot directory exists with at least one artifact.
  Future<bool> hasSnapshot() async {
    final dir = Directory(snapshotDir);
    if (!await dir.exists()) return false;
    if (await File(missingSnapshotPath).exists()) return true;
    final builds = Directory(buildsDir);
    if (!await builds.exists()) return false;
    return builds.list().any((e) => e is File && e.path.endsWith('.json'));
  }

  /// Clear any previous undo snapshot folder (recursive).
  Future<void> clear() async {
    final dir = Directory(snapshotDir);
    if (await dir.exists()) {
      await dir.delete(recursive: true);
    }
  }

  /// Capture [buildBlobs] + optional live `missing_by_build.json` into the
  /// undo folder. Replaces any prior snapshot.
  ///
  /// [buildBlobs] keys are build ids; values are host-encoded bytes.
  Future<void> capture({
    required Map<String, Uint8List> buildBlobs,
    bool copyLiveMissingList = true,
  }) async {
    await clear();
    await Directory(buildsDir).create(recursive: true);

    if (copyLiveMissingList) {
      final live = File(_root.fillInMissingByBuildPath);
      if (await live.exists()) {
        final bytes = await _readCapped(live, missingMaxBytes);
        await _atomicWrite(missingSnapshotPath, bytes);
      }
    }

    for (final entry in buildBlobs.entries) {
      final id = entry.key.trim();
      if (id.isEmpty) {
        throw BulkFillInUndoSnapshotException('build id must be non-empty');
      }
      if (entry.value.lengthInBytes > buildMaxBytes) {
        throw BulkFillInUndoSnapshotException(
          'build snapshot exceeds size limit '
          '(${entry.value.lengthInBytes} > $buildMaxBytes bytes)',
        );
      }
      await _atomicWrite(buildSnapshotPath(id), entry.value);
    }
  }

  /// Restore live `missing_by_build.json` from the snapshot (or delete it when
  /// the snapshot had no missing-list file). Returns per-build blobs.
  Future<Map<String, Uint8List>> restore() async {
    final dir = Directory(snapshotDir);
    if (!await dir.exists()) {
      throw BulkFillInUndoSnapshotException('no bulk undo snapshot present');
    }

    final snapMissing = File(missingSnapshotPath);
    final liveMissing = File(_root.fillInMissingByBuildPath);
    if (await snapMissing.exists()) {
      final bytes = await _readCapped(snapMissing, missingMaxBytes);
      await Directory(_root.fillInCacheDir).create(recursive: true);
      await _atomicWrite(liveMissing.path, bytes);
    } else if (await liveMissing.exists()) {
      await liveMissing.delete();
    }

    final out = <String, Uint8List>{};
    final builds = Directory(buildsDir);
    if (await builds.exists()) {
      await for (final entity in builds.list()) {
        if (entity is! File) continue;
        if (!entity.path.endsWith('.json')) continue;
        final name = entity.uri.pathSegments.isEmpty
            ? ''
            : entity.uri.pathSegments.last;
        final id = name.endsWith('.json')
            ? name.substring(0, name.length - '.json'.length)
            : name;
        if (id.isEmpty) continue;
        out[id] = await _readCapped(entity, buildMaxBytes);
      }
    }
    return Map<String, Uint8List>.unmodifiable(out);
  }

  Future<Uint8List> _readCapped(File file, int maxBytes) async {
    if (maxBytes < 1) {
      throw ArgumentError.value(maxBytes, 'maxBytes', 'must be >= 1');
    }
    final handle = await file.open(mode: FileMode.read);
    try {
      final length = await handle.length();
      if (length > maxBytes) {
        throw BulkFillInUndoSnapshotException(
          'file exceeds size limit ($length > $maxBytes bytes)',
        );
      }
      if (length == 0) return Uint8List(0);
      return await handle.read(length);
    } finally {
      await handle.close();
    }
  }

  Future<void> _atomicWrite(String path, Uint8List bytes) async {
    final parent = File(path).parent;
    await parent.create(recursive: true);
    final tmp = File('$path.tmp');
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
      await tmp.rename(path);
    } catch (_) {
      if (await tmp.exists()) {
        await tmp.delete();
      }
      rethrow;
    }
  }
}
