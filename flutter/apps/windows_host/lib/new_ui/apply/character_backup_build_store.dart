import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:destiny2_storage/destiny2_storage.dart';

import 'worn_loadout.dart';

/// Current on-disk schema for [CharacterBackupBuildStore].
const int kCharacterBackupSchemaVersion = 1;

/// Soft cap for `{StorageRoot}/builds/character_backups.json` reads.
const int kCharacterBackupStoreMaxBytes = 2 * 1024 * 1024;

/// Thrown when the character backup store cannot be read safely.
class CharacterBackupBuildStoreException implements Exception {
  CharacterBackupBuildStoreException(this.message);

  final String message;

  @override
  String toString() => message;
}

/// One app-owned Apply auto-backup (never written into the matrix).
class CharacterBackupBuildRecord {
  const CharacterBackupBuildRecord({
    required this.id,
    required this.name,
    required this.createdAt,
    required this.worn,
    this.exoticArmorName,
    this.exoticWeaponName,
  });

  final String id;
  final String name;
  final String createdAt;
  final WornLoadout worn;

  /// Optional exotic labels for browse tiles (never guessed from first slot).
  final String? exoticArmorName;
  final String? exoticWeaponName;

  Map<String, dynamic> toJson() => <String, dynamic>{
        'id': id,
        'name': name,
        'createdAt': createdAt,
        'source': kAutoBackupSourceLine,
        'worn': worn.toJson(),
        if (exoticArmorName != null && exoticArmorName!.trim().isNotEmpty)
          'exoticArmorName': exoticArmorName!.trim(),
        if (exoticWeaponName != null && exoticWeaponName!.trim().isNotEmpty)
          'exoticWeaponName': exoticWeaponName!.trim(),
      };

  factory CharacterBackupBuildRecord.fromJson(Map<String, dynamic> json) {
    final id = (json['id'] as String? ?? '').trim();
    if (id.isEmpty) {
      throw CharacterBackupBuildStoreException('backup missing id');
    }
    final wornRaw = json['worn'];
    if (wornRaw is! Map) {
      throw CharacterBackupBuildStoreException('backup $id missing worn');
    }
    final wornMap = wornRaw is Map<String, dynamic>
        ? wornRaw
        : wornRaw.map((k, v) => MapEntry(k.toString(), v));
    return CharacterBackupBuildRecord(
      id: id,
      name: (json['name'] as String? ?? '').trim(),
      createdAt: (json['createdAt'] as String? ?? '').trim(),
      worn: WornLoadout.fromJson(
        Map<String, dynamic>.from(wornMap),
      ),
      exoticArmorName: (json['exoticArmorName'] as String?)?.trim(),
      exoticWeaponName: (json['exoticWeaponName'] as String?)?.trim(),
    );
  }
}

/// Source line shown on Auto backup cards (mockup 09c).
const String kAutoBackupSourceLine = 'Saved from what you were wearing';

/// Id prefix for in-memory [MockBuild] rows projected from this store.
const String kAutoBackupBuildIdPrefix = 'auto-backup-';

/// Persistence API for Apply auto-backups (file store or in-memory tests).
abstract class CharacterBackupStoreApi {
  Future<List<CharacterBackupBuildRecord>> loadAll();

  Future<CharacterBackupBuildRecord> saveBackup({
    required String name,
    required WornLoadout worn,
    DateTime? createdAt,
    String? exoticArmorName,
    String? exoticWeaponName,
  });
}

/// In-memory store for widget tests (avoids dart:io under fake async).
class MemoryCharacterBackupStore implements CharacterBackupStoreApi {
  MemoryCharacterBackupStore({this.idFactory});

  final String Function()? idFactory;
  final List<CharacterBackupBuildRecord> _backups = [];

  @override
  Future<List<CharacterBackupBuildRecord>> loadAll() async =>
      List<CharacterBackupBuildRecord>.unmodifiable(_backups);

  @override
  Future<CharacterBackupBuildRecord> saveBackup({
    required String name,
    required WornLoadout worn,
    DateTime? createdAt,
    String? exoticArmorName,
    String? exoticWeaponName,
  }) async {
    final trimmed = name.trim();
    if (trimmed.isEmpty) {
      throw ArgumentError.value(name, 'name', 'must be non-empty');
    }
    final now = createdAt ?? DateTime.now().toUtc();
    final id = (idFactory?.call() ??
            '${now.microsecondsSinceEpoch}-${_backups.length}')
        .trim();
    final record = CharacterBackupBuildRecord(
      id: id,
      name: trimmed,
      createdAt: now.toIso8601String(),
      worn: worn,
      exoticArmorName: exoticArmorName,
      exoticWeaponName: exoticWeaponName,
    );
    _backups.add(record);
    return record;
  }
}

/// App-private character Apply backups under `{StorageRoot}/builds/`.
///
/// Writes only [StorageRoot.characterBackupsPath] via `.tmp` + rename.
/// Corrupt files throw and are never rewritten. Older backups are kept.
class CharacterBackupBuildStore implements CharacterBackupStoreApi {
  CharacterBackupBuildStore({
    required StorageRoot root,
    this.maxBytes = kCharacterBackupStoreMaxBytes,
    this.beforeRename,
    this.backupStampForTest,
    this.idFactory,
  }) : _root = root;

  final StorageRoot _root;
  final int maxBytes;
  final Future<void> Function()? beforeRename;
  final String? backupStampForTest;
  final String Function()? idFactory;

  String get storePath => _root.characterBackupsPath;

  String get _tempPath => '$storePath.tmp';

  @override
  Future<List<CharacterBackupBuildRecord>> loadAll() async {
    final file = File(storePath);
    if (!await file.exists()) return const [];
    try {
      return (await _parseFile(file)).backups;
    } on CharacterBackupBuildStoreException {
      rethrow;
    } catch (e) {
      throw CharacterBackupBuildStoreException(
        'character_backups unreadable: $e',
      );
    }
  }

  /// Appends one backup. Unique [id] even when names collide in the same minute.
  @override
  Future<CharacterBackupBuildRecord> saveBackup({
    required String name,
    required WornLoadout worn,
    DateTime? createdAt,
    String? exoticArmorName,
    String? exoticWeaponName,
  }) async {
    final trimmed = name.trim();
    if (trimmed.isEmpty) {
      throw ArgumentError.value(name, 'name', 'must be non-empty');
    }
    await Directory(_root.buildsDir).create(recursive: true);

    final existingFile = File(storePath);
    final backups = <CharacterBackupBuildRecord>[];
    if (await existingFile.exists()) {
      // Parse first — corrupt files throw and are never overwritten.
      final parsed = await _parseFile(existingFile);
      backups.addAll(parsed.backups);
      await _copyExistingToTimestampedSibling(existingFile);
    }

    final now = createdAt ?? DateTime.now().toUtc();
    final id = (idFactory?.call() ?? _defaultId(now)).trim();
    if (id.isEmpty) {
      throw StateError('backup id factory returned empty');
    }
    if (backups.any((b) => b.id == id)) {
      throw CharacterBackupBuildStoreException('duplicate backup id: $id');
    }

    final record = CharacterBackupBuildRecord(
      id: id,
      name: trimmed,
      createdAt: now.toIso8601String(),
      worn: worn,
      exoticArmorName: exoticArmorName,
      exoticWeaponName: exoticWeaponName,
    );
    backups.add(record);
    await _writeAtomic(backups: backups);
    return record;
  }

  Future<_ParsedBackupStore> _parseFile(File file) async {
    final bytes = await _readCappedBytes(file);
    final text = utf8.decode(bytes);
    if (text.trim().isEmpty) {
      return const _ParsedBackupStore(
        schemaVersion: kCharacterBackupSchemaVersion,
        backups: [],
      );
    }
    late final Object? decoded;
    try {
      decoded = jsonDecode(text);
    } catch (e) {
      throw CharacterBackupBuildStoreException(
        'character_backups corrupt JSON: $e',
      );
    }
    if (decoded is! Map) {
      throw CharacterBackupBuildStoreException(
        'character_backups root must be an object',
      );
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
    if (schemaVersion != null &&
        schemaVersion != kCharacterBackupSchemaVersion) {
      throw CharacterBackupBuildStoreException(
        'character_backups unsupported schemaVersion=$schemaVersion',
      );
    }
    final listRaw = map['backups'];
    if (listRaw == null) {
      return _ParsedBackupStore(
        schemaVersion: schemaVersion ?? kCharacterBackupSchemaVersion,
        backups: const [],
      );
    }
    if (listRaw is! List) {
      throw CharacterBackupBuildStoreException(
        'character_backups backups must be a list',
      );
    }
    final backups = <CharacterBackupBuildRecord>[];
    for (final entry in listRaw) {
      if (entry is! Map) {
        throw CharacterBackupBuildStoreException(
          'character_backups entry must be an object',
        );
      }
      backups.add(
        CharacterBackupBuildRecord.fromJson(
          Map<String, dynamic>.from(
            entry.map((k, v) => MapEntry(k.toString(), v)),
          ),
        ),
      );
    }
    return _ParsedBackupStore(
      schemaVersion: schemaVersion ?? kCharacterBackupSchemaVersion,
      backups: backups,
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
        throw CharacterBackupBuildStoreException(
          'file exceeds size limit ($length > $maxBytes bytes)',
        );
      }
      if (length == 0) return Uint8List(0);
      return await handle.read(length);
    } finally {
      await handle.close();
    }
  }

  Future<void> _writeAtomic({
    required List<CharacterBackupBuildRecord> backups,
  }) async {
    final payload = <String, dynamic>{
      'schemaVersion': kCharacterBackupSchemaVersion,
      'backups': [for (final b in backups) b.toJson()],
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

  Future<void> _copyExistingToTimestampedSibling(File source) async {
    final stamp = backupStampForTest ??
        DateTime.now()
            .toUtc()
            .toIso8601String()
            .replaceAll(':', '')
            .replaceAll('.', '');
    final bakPath = '$storePath.bak-$stamp';
    final bak = File(bakPath);
    await bak.create(exclusive: true);
    final bytes = await source.readAsBytes();
    final handle = await bak.open(mode: FileMode.writeOnly);
    try {
      await handle.writeFrom(bytes);
      await handle.flush();
    } finally {
      await handle.close();
    }
  }

  String _defaultId(DateTime utc) {
    final stamp = utc.toIso8601String().replaceAll(':', '').replaceAll('.', '');
    return '$stamp-${utc.microsecondsSinceEpoch}';
  }
}

class _ParsedBackupStore {
  const _ParsedBackupStore({
    required this.schemaVersion,
    required this.backups,
  });

  final int schemaVersion;
  final List<CharacterBackupBuildRecord> backups;
}
