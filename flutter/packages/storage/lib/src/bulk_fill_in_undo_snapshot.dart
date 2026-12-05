import 'dart:convert';
import 'dart:io';
import 'dart:math';
import 'dart:typed_data';

import 'package:path/path.dart' as p;

import 'fill_in_missing_list_store.dart';
import 'storage_root.dart';

/// Soft cap for one build snapshot blob under the bulk undo folder.
const int kBulkFillInBuildSnapshotMaxBytes = 256 * 1024;

/// Soft cap for one per-build Fill In plan blob inside the undo folder.
const int kBulkFillInPlanSnapshotMaxBytes = 256 * 1024;

/// Soft cap for the undo manifest JSON.
const int kBulkFillInManifestMaxBytes = 64 * 1024;

/// Build ids allowed in undo snapshot paths (no traversal / separators).
final RegExp kBulkFillInSafeBuildId = RegExp(r'^[A-Za-z0-9._-]+$');

/// True when [buildId] is safe to use as a snapshot path segment.
bool isBulkFillInSafeBuildId(String buildId) {
  final id = buildId.trim();
  return id.isNotEmpty && kBulkFillInSafeBuildId.hasMatch(id);
}

/// Thrown when the Bulk Fill In undo snapshot cannot be read or written safely.
class BulkFillInUndoSnapshotException implements Exception {
  BulkFillInUndoSnapshotException(this.message);

  final String message;

  @override
  String toString() => message;
}

/// Result of restoring a bulk undo snapshot (builds + scoped plan entries).
class BulkFillInUndoRestorePayload {
  const BulkFillInUndoRestorePayload({
    required this.buildBlobs,
    required this.priorPlanBlobs,
  });

  /// Opaque MockBuild JSON blobs keyed by build id.
  final Map<String, Uint8List> buildBlobs;

  /// Prior Fill In plan bytes per frozen id. `null` means [clearBuild] on restore.
  final Map<String, Uint8List?> priorPlanBlobs;
}

/// Disk snapshot taken before a bulk Fill In write pass.
///
/// Layout under `{StorageRoot}/fill_in/bulk_undo_snapshot/`:
/// - `manifest.json` — frozen ids + which ids had a prior plan entry
/// - `builds/<id>.json` — opaque per-build app-copy blobs
/// - `plans/<id>.json` — prior Fill In plan JSON for ids that had an entry
///
/// Capture writes into `bulk_undo_snapshot.new/` first, then swaps the folder
/// in. Call [invalidate] before a new Confirm so a failed capture cannot leave
/// an earlier run's snapshot offered as Undo.
///
/// Restore updates only the requested ids via [FillInMissingListStore.saveBuildPlan]
/// / [clearBuild] — never deletes the live `missing_by_build.json` file and
/// never rewrites unrelated build ids.
class BulkFillInUndoSnapshotStore {
  BulkFillInUndoSnapshotStore({
    required StorageRoot root,
    this.buildMaxBytes = kBulkFillInBuildSnapshotMaxBytes,
    this.planMaxBytes = kBulkFillInPlanSnapshotMaxBytes,
    this.manifestMaxBytes = kBulkFillInManifestMaxBytes,
    this.beforeRename,
    this.beforeStagingSwap,
  }) : _root = root;

  final StorageRoot _root;

  final int buildMaxBytes;
  final int planMaxBytes;
  final int manifestMaxBytes;

  /// Test hook after a unique `.tmp` is flushed, before rename.
  final Future<void> Function()? beforeRename;

  /// Test hook after live→`.old` rename, before staging→live swap.
  final Future<void> Function()? beforeStagingSwap;

  String get snapshotDir => _root.bulkFillInUndoSnapshotDir;

  String get stagingDir => '$snapshotDir.new';

  String get _oldDir => '$snapshotDir.old';

  String get buildsDir => p.join(snapshotDir, 'builds');

  String get plansDir => p.join(snapshotDir, 'plans');

  String get manifestPath => p.join(snapshotDir, 'manifest.json');

  String buildSnapshotPath(String buildId) =>
      p.join(buildsDir, '$buildId.json');

  String planSnapshotPath(String buildId) => p.join(plansDir, '$buildId.json');

  /// True when a usable snapshot (with manifest) is present.
  Future<bool> hasSnapshot() async {
    final manifest = File(manifestPath);
    return manifest.exists();
  }

  /// Delete any live / staging / `.old` snapshot folders (new Confirm prep).
  Future<void> invalidate() async {
    for (final path in [snapshotDir, stagingDir, _oldDir]) {
      final dir = Directory(path);
      if (await dir.exists()) {
        await dir.delete(recursive: true);
      }
    }
  }

  /// Capture [buildBlobs] + per-id prior plans into a staging folder, then swap.
  ///
  /// [priorPlanBlobs] values are `null` when that frozen id had no prior plan
  /// entry (restore will [clearBuild] only that id). Keys are trimmed the same
  /// way as [isBulkFillInSafeBuildId].
  Future<void> capture({
    required Map<String, Uint8List> buildBlobs,
    required Map<String, Uint8List?> priorPlanBlobs,
  }) async {
    if (buildBlobs.isEmpty) {
      throw BulkFillInUndoSnapshotException('buildBlobs must be non-empty');
    }
    final trimmedBuilds = <String, Uint8List>{
      for (final e in buildBlobs.entries) e.key.trim(): e.value,
    };
    final trimmedPlans = <String, Uint8List?>{
      for (final e in priorPlanBlobs.entries) e.key.trim(): e.value,
    };
    for (final id in {...trimmedBuilds.keys, ...trimmedPlans.keys}) {
      _requireSafeBuildId(id);
    }

    final staging = Directory(stagingDir);
    if (await staging.exists()) {
      await staging.delete(recursive: true);
    }
    final stagingBuilds = Directory(p.join(stagingDir, 'builds'));
    final stagingPlans = Directory(p.join(stagingDir, 'plans'));
    await stagingBuilds.create(recursive: true);
    await stagingPlans.create(recursive: true);

    final hadPrior = <String, bool>{};
    for (final entry in trimmedPlans.entries) {
      final id = entry.key;
      final bytes = entry.value;
      if (bytes == null) {
        hadPrior[id] = false;
        continue;
      }
      if (bytes.lengthInBytes > planMaxBytes) {
        throw BulkFillInUndoSnapshotException(
          'plan snapshot exceeds size limit '
          '(${bytes.lengthInBytes} > $planMaxBytes bytes)',
        );
      }
      hadPrior[id] = true;
      await _atomicWrite(p.join(stagingPlans.path, '$id.json'), bytes);
    }

    for (final entry in trimmedBuilds.entries) {
      final id = entry.key;
      if (entry.value.lengthInBytes > buildMaxBytes) {
        throw BulkFillInUndoSnapshotException(
          'build snapshot exceeds size limit '
          '(${entry.value.lengthInBytes} > $buildMaxBytes bytes)',
        );
      }
      await _atomicWrite(p.join(stagingBuilds.path, '$id.json'), entry.value);
      hadPrior.putIfAbsent(id, () => false);
    }

    final manifest = <String, dynamic>{
      'version': 1,
      'buildIds': [for (final id in trimmedBuilds.keys) id],
      'hadPriorPlan': hadPrior,
    };
    final manifestBytes = Uint8List.fromList(
      utf8.encode(const JsonEncoder.withIndent('  ').convert(manifest)),
    );
    if (manifestBytes.lengthInBytes > manifestMaxBytes) {
      throw BulkFillInUndoSnapshotException(
        'manifest exceeds size limit '
        '(${manifestBytes.lengthInBytes} > $manifestMaxBytes bytes)',
      );
    }
    await _atomicWrite(p.join(stagingDir, 'manifest.json'), manifestBytes);

    // Swap staging into place only after the full snapshot is written.
    final live = Directory(snapshotDir);
    final old = Directory(_oldDir);
    if (await old.exists()) {
      await old.delete(recursive: true);
    }
    var movedLiveAside = false;
    if (await live.exists()) {
      await live.rename(_oldDir);
      movedLiveAside = true;
    }
    try {
      final swapHook = beforeStagingSwap;
      if (swapHook != null) await swapHook();
      await staging.rename(snapshotDir);
    } catch (e) {
      // SF1: if .new → live fails, put .old back so Undo still has a snapshot.
      if (movedLiveAside &&
          await old.exists() &&
          !await Directory(snapshotDir).exists()) {
        await old.rename(snapshotDir);
      }
      rethrow;
    }
    if (await old.exists()) {
      await old.delete(recursive: true);
    }
  }

  /// Load the snapshot payload (does not mutate the Fill In store).
  Future<BulkFillInUndoRestorePayload> loadRestorePayload() async {
    if (!await hasSnapshot()) {
      throw BulkFillInUndoSnapshotException('no bulk undo snapshot present');
    }
    final manifestBytes = await _readCapped(File(manifestPath), manifestMaxBytes);
    final manifest =
        jsonDecode(utf8.decode(manifestBytes)) as Map<String, dynamic>;
    final rawIds = manifest['buildIds'];
    final hadPriorRaw = manifest['hadPriorPlan'];
    if (rawIds is! List || hadPriorRaw is! Map) {
      throw BulkFillInUndoSnapshotException('manifest missing buildIds/hadPriorPlan');
    }

    final buildBlobs = <String, Uint8List>{};
    final priorPlanBlobs = <String, Uint8List?>{};
    for (final raw in rawIds) {
      if (raw is! String) continue;
      final id = raw.trim();
      _requireSafeBuildId(id);
      final buildFile = File(buildSnapshotPath(id));
      if (!await buildFile.exists()) {
        throw BulkFillInUndoSnapshotException('missing build blob for $id');
      }
      buildBlobs[id] = await _readCapped(buildFile, buildMaxBytes);
      final hadPrior = hadPriorRaw[id] == true;
      if (hadPrior) {
        final planFile = File(planSnapshotPath(id));
        if (!await planFile.exists()) {
          throw BulkFillInUndoSnapshotException('missing plan blob for $id');
        }
        priorPlanBlobs[id] = await _readCapped(planFile, planMaxBytes);
      } else {
        priorPlanBlobs[id] = null;
      }
    }
    return BulkFillInUndoRestorePayload(
      buildBlobs: Map<String, Uint8List>.unmodifiable(buildBlobs),
      priorPlanBlobs: Map<String, Uint8List?>.unmodifiable(priorPlanBlobs),
    );
  }

  /// Apply scoped plan restore via [fillInStore], then return build blobs.
  ///
  /// Never deletes the live `missing_by_build.json` file. Only touches
  /// [onlyIds] when provided (else all frozen ids in the manifest):
  /// [saveBuildPlan] when a prior entry existed, [clearBuild] otherwise.
  Future<Map<String, Uint8List>> restorePlansAndBuilds({
    required FillInMissingListStore fillInStore,
    Set<String>? onlyIds,
  }) async {
    final payload = await loadRestorePayload();
    final planEntries = onlyIds == null
        ? payload.priorPlanBlobs.entries
        : payload.priorPlanBlobs.entries.where(
            (e) => onlyIds.contains(e.key.trim()),
          );
    for (final entry in planEntries) {
      final id = entry.key.trim();
      final bytes = entry.value;
      if (bytes == null) {
        await fillInStore.clearBuild(id);
        continue;
      }
      final decoded = jsonDecode(utf8.decode(bytes));
      if (decoded is! Map<String, dynamic>) {
        throw BulkFillInUndoSnapshotException('plan blob for $id is not an object');
      }
      await fillInStore.saveBuildPlan(
        FillInSavedBuildPlan.fromJson(id, decoded),
      );
    }
    if (onlyIds == null) {
      return payload.buildBlobs;
    }
    return Map<String, Uint8List>.unmodifiable({
      for (final e in payload.buildBlobs.entries)
        if (onlyIds.contains(e.key.trim())) e.key.trim(): e.value,
    });
  }

  void _requireSafeBuildId(String buildId) {
    if (!isBulkFillInSafeBuildId(buildId)) {
      throw BulkFillInUndoSnapshotException(
        'unsafe build id for snapshot path: "$buildId"',
      );
    }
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
    final stamp =
        '${DateTime.now().microsecondsSinceEpoch}-${Random().nextInt(1 << 20)}';
    final tmp = File('$path.$stamp.tmp');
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

/// Encode a [FillInSavedBuildPlan] for the undo snapshot `plans/` folder.
Uint8List encodeFillInPlanSnapshot(FillInSavedBuildPlan plan) {
  return Uint8List.fromList(utf8.encode(jsonEncode(plan.toJson())));
}
