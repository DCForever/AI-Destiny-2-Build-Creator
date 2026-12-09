import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:destiny2_app/destiny2_app.dart';
import 'package:destiny2_storage/destiny2_storage.dart';

/// Current on-disk schema for [ApplyLogStore].
const int kApplyLogSchemaVersion = 1;

/// Soft cap for `{StorageRoot}/builds/apply_log.json` reads.
const int kApplyLogStoreMaxBytes = 512 * 1024;

/// Hard cap: only the newest [kApplyLogMaxEntries] entries are kept.
const int kApplyLogMaxEntries = 20;

const String kApplyLogResultSucceeded = 'succeeded';
const String kApplyLogResultPartlySucceeded = 'partly succeeded';
const String kApplyLogResultFailed = 'failed';

const String kApplyLogNoBackupOutcome = 'no backup';

/// Thrown when the apply log cannot be read safely.
class ApplyLogStoreException implements Exception {
  ApplyLogStoreException(this.message);

  final String message;

  @override
  String toString() => message;
}

/// One Apply-to-character log row (app-owned; no instance ids / tokens).
class ApplyLogEntry {
  const ApplyLogEntry({
    required this.timestamp,
    required this.buildId,
    required this.buildName,
    required this.characterLabel,
    required this.result,
    required this.equips,
    required this.moves,
    required this.backupOutcome,
  });

  /// ISO-8601 timestamp (stored as produced; UI shows local time).
  final String timestamp;
  final String buildId;
  final String buildName;
  final String characterLabel;
  final String result;
  final int equips;
  final int moves;
  final String backupOutcome;

  Map<String, dynamic> toJson() => <String, dynamic>{
        'timestamp': timestamp,
        'buildId': buildId,
        'buildName': buildName,
        'characterLabel': characterLabel,
        'result': result,
        'equips': equips,
        'moves': moves,
        'backupOutcome': backupOutcome,
      };

  factory ApplyLogEntry.fromJson(Map<String, dynamic> json) {
    final buildId = (json['buildId'] as String? ?? '').trim();
    if (buildId.isEmpty) {
      throw ApplyLogStoreException('apply log entry missing buildId');
    }
    final equipsRaw = json['equips'];
    final movesRaw = json['moves'];
    final equips = equipsRaw is int
        ? equipsRaw
        : equipsRaw is num
            ? equipsRaw.toInt()
            : null;
    final moves = movesRaw is int
        ? movesRaw
        : movesRaw is num
            ? movesRaw.toInt()
            : null;
    if (equips == null || moves == null) {
      throw ApplyLogStoreException('apply log entry $buildId missing counts');
    }
    return ApplyLogEntry(
      timestamp: (json['timestamp'] as String? ?? '').trim(),
      buildId: buildId,
      buildName: (json['buildName'] as String? ?? '').trim(),
      characterLabel: (json['characterLabel'] as String? ?? '').trim(),
      result: (json['result'] as String? ?? '').trim(),
      equips: equips,
      moves: moves,
      backupOutcome: (json['backupOutcome'] as String? ?? '').trim(),
    );
  }
}

String applyLogBackedUpOutcome(String name) {
  final trimmed = name.trim();
  return 'backed up as $trimmed';
}

String applyLogAlreadySavedOutcome(String name) {
  final trimmed = name.trim();
  return 'already saved as $trimmed';
}

/// Classify a finished Apply progress into log result wording.
String classifyApplyLogResult({
  required int appliedCount,
  required int failedCount,
}) {
  if (failedCount == 0 && appliedCount > 0) {
    return kApplyLogResultSucceeded;
  }
  if (appliedCount > 0 && failedCount > 0) {
    return kApplyLogResultPartlySucceeded;
  }
  return kApplyLogResultFailed;
}

/// True when progress shows Bungie writes were reached (not pre-write gates).
bool applyProgressReachedWrites(
  ApplyToCharacterProgress progress, {
  required String inventoryMissingReason,
  required String inventoryReadFailedReason,
}) {
  if (progress.running) return false;
  for (final item in progress.items) {
    if (item.state == ApplyItemState.done) return true;
    if (item.state != ApplyItemState.failed) continue;
    final reason = (item.reason ?? '').trim();
    if (reason == inventoryMissingReason ||
        reason == inventoryReadFailedReason) {
      continue;
    }
    return true;
  }
  return false;
}

/// Local-time label for an ISO timestamp (empty → raw / fallback).
String formatApplyLogTimestampLocal(String iso) {
  final parsed = DateTime.tryParse(iso);
  if (parsed == null) return iso.trim().isEmpty ? '—' : iso;
  final local = parsed.toLocal();
  final hour24 = local.hour;
  final hour12 = hour24 % 12 == 0 ? 12 : hour24 % 12;
  final ampm = hour24 >= 12 ? 'PM' : 'AM';
  final mm = local.minute.toString().padLeft(2, '0');
  final y = local.year.toString().padLeft(4, '0');
  final mo = local.month.toString().padLeft(2, '0');
  final d = local.day.toString().padLeft(2, '0');
  return '$y-$mo-$d $hour12:$mm $ampm';
}

/// Persistence API for the Apply log (file store or in-memory tests).
abstract class ApplyLogStoreApi {
  Future<List<ApplyLogEntry>> loadAll();

  Future<ApplyLogEntry> append(ApplyLogEntry entry);
}

/// In-memory store for widget tests.
class MemoryApplyLogStore implements ApplyLogStoreApi {
  MemoryApplyLogStore();

  final List<ApplyLogEntry> _entries = [];

  @override
  Future<List<ApplyLogEntry>> loadAll() async =>
      List<ApplyLogEntry>.unmodifiable(_entries);

  @override
  Future<ApplyLogEntry> append(ApplyLogEntry entry) async {
    _entries.insert(0, entry);
    if (_entries.length > kApplyLogMaxEntries) {
      _entries.removeRange(kApplyLogMaxEntries, _entries.length);
    }
    return entry;
  }
}

/// App-private Apply log under `{StorageRoot}/builds/apply_log.json`.
///
/// Writes only [StorageRoot.applyLogPath] via `.tmp` + rename.
/// Corrupt / unsupported schema throws and is never overwritten.
/// No timestamped `.bak-*` siblings.
class ApplyLogStore implements ApplyLogStoreApi {
  ApplyLogStore({
    required StorageRoot root,
    this.maxBytes = kApplyLogStoreMaxBytes,
    this.beforeRename,
  }) : _root = root;

  final StorageRoot _root;
  final int maxBytes;
  final Future<void> Function()? beforeRename;

  String get storePath => _root.applyLogPath;

  String get _tempPath => '$storePath.tmp';

  @override
  Future<List<ApplyLogEntry>> loadAll() async {
    final file = File(storePath);
    if (!await file.exists()) return const [];
    try {
      return (await _parseFile(file)).entries;
    } on ApplyLogStoreException {
      rethrow;
    } catch (e) {
      throw ApplyLogStoreException('apply_log unreadable: $e');
    }
  }

  /// Prepends [entry] (newest first) and drops anything past [kApplyLogMaxEntries].
  @override
  Future<ApplyLogEntry> append(ApplyLogEntry entry) async {
    await Directory(_root.buildsDir).create(recursive: true);

    final existingFile = File(storePath);
    final entries = <ApplyLogEntry>[];
    if (await existingFile.exists()) {
      // Parse first — corrupt / unsupported version never overwritten.
      final parsed = await _parseFile(existingFile);
      entries.addAll(parsed.entries);
    }

    entries.insert(0, entry);
    if (entries.length > kApplyLogMaxEntries) {
      entries.removeRange(kApplyLogMaxEntries, entries.length);
    }
    await _writeAtomic(entries: entries);
    return entry;
  }

  Future<_ParsedApplyLog> _parseFile(File file) async {
    final bytes = await _readCappedBytes(file);
    final text = utf8.decode(bytes);
    if (text.trim().isEmpty) {
      return const _ParsedApplyLog(
        schemaVersion: kApplyLogSchemaVersion,
        entries: [],
      );
    }
    late final Object? decoded;
    try {
      decoded = jsonDecode(text);
    } catch (e) {
      throw ApplyLogStoreException('apply_log corrupt JSON: $e');
    }
    if (decoded is! Map) {
      throw ApplyLogStoreException('apply_log root must be an object');
    }
    final map = Map<String, dynamic>.from(
      decoded.map((k, v) => MapEntry(k.toString(), v)),
    );
    final versionRaw = map['schemaVersion'];
    final schemaVersion = versionRaw is int
        ? versionRaw
        : versionRaw is num
            ? versionRaw.toInt()
            : null;
    if (schemaVersion != null && schemaVersion != kApplyLogSchemaVersion) {
      throw ApplyLogStoreException(
        'apply_log unsupported schemaVersion=$schemaVersion',
      );
    }
    final listRaw = map['entries'];
    if (listRaw == null) {
      return _ParsedApplyLog(
        schemaVersion: schemaVersion ?? kApplyLogSchemaVersion,
        entries: const [],
      );
    }
    if (listRaw is! List) {
      throw ApplyLogStoreException('apply_log entries must be a list');
    }
    final entries = <ApplyLogEntry>[];
    for (final row in listRaw) {
      if (row is! Map) {
        throw ApplyLogStoreException('apply_log entry must be an object');
      }
      entries.add(
        ApplyLogEntry.fromJson(
          Map<String, dynamic>.from(
            row.map((k, v) => MapEntry(k.toString(), v)),
          ),
        ),
      );
    }
    return _ParsedApplyLog(
      schemaVersion: schemaVersion ?? kApplyLogSchemaVersion,
      entries: entries,
    );
  }

  Future<Uint8List> _readCappedBytes(File file) async {
    if (maxBytes < 1) {
      throw ArgumentError.value(maxBytes, 'maxBytes', 'must be >= 1');
    }
    final handle = await file.open(mode: FileMode.read);
    try {
      final length = await handle.length();
      if (length > maxBytes) {
        throw ApplyLogStoreException(
          'file exceeds size limit ($length > $maxBytes bytes)',
        );
      }
      if (length == 0) return Uint8List(0);
      return await handle.read(length);
    } finally {
      await handle.close();
    }
  }

  Future<void> _writeAtomic({required List<ApplyLogEntry> entries}) async {
    final payload = <String, dynamic>{
      'schemaVersion': kApplyLogSchemaVersion,
      'entries': [for (final e in entries) e.toJson()],
    };
    final bytes = Uint8List.fromList(
      utf8.encode('${const JsonEncoder.withIndent('  ').convert(payload)}\n'),
    );
    final tmp = File(_tempPath);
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
      await tmp.rename(storePath);
    } catch (_) {
      if (await tmp.exists()) {
        await tmp.delete();
      }
      rethrow;
    }
  }
}

class _ParsedApplyLog {
  const _ParsedApplyLog({
    required this.schemaVersion,
    required this.entries,
  });

  final int schemaVersion;
  final List<ApplyLogEntry> entries;
}
