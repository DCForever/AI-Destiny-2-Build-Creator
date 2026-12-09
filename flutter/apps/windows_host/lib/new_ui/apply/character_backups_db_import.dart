import 'dart:convert';
import 'dart:developer' as developer;
import 'dart:io';
import 'dart:typed_data';

import 'package:destiny2_db/destiny2_db.dart';
import 'package:destiny2_storage/destiny2_storage.dart';

import 'character_backup_build_store.dart';

/// One-time import read cap (allows existing files over the 2 MiB soft write cap).
const int kCharacterBackupImportMaxBytes = 16 * 1024 * 1024;

/// Resolve the library user that owns auto-backup builds.
///
/// Prefers the last inventory-synced Bungie user; otherwise ensures the
/// local-library row (same pattern as Sets/Builds library controllers).
Future<int> resolveAutoBackupUserId(AppDatabase db) async {
  final synced = await findLastSyncedBungieUser(db);
  if (synced != null) return synced.id;
  final local = await ensureUser(
    db,
    bungieMembershipId: kLocalLibraryMembershipId,
    membershipType: 0,
    displayName: 'Local library',
  );
  return local.id;
}

/// Run the one-time character_backups.json → Drift import if needed.
///
/// Never modifies or deletes [StorageRoot.characterBackupsPath] or any `.bak-*`.
/// Corrupt / wrong-schema / oversize → attention meta, marker unset, 0 rows.
Future<CharacterBackupsImportResult> maybeImportCharacterBackups({
  required AppDatabase db,
  required StorageRoot root,
  int? userId,
  int maxBytes = kCharacterBackupImportMaxBytes,
  String? nowIso,
  bool Function()? crashBeforeCommitForTest,
}) async {
  if (await isCharacterBackupsImportDone(db)) {
    return const CharacterBackupsImportResult(
      insertedCount: 0,
      alreadyDone: true,
      markerSet: true,
    );
  }

  final resolvedUserId = userId ?? await resolveAutoBackupUserId(db);
  final now = nowIso ?? DateTime.now().toUtc().toIso8601String();
  final path = root.characterBackupsPath;
  final file = File(path);

  if (!await file.exists()) {
    // Nothing to import — set marker so new backups go to DB only.
    return importCharacterBackupsInTransaction(
      db,
      userId: resolvedUserId,
      backups: const [],
      now: now,
      crashBeforeCommitForTest: crashBeforeCommitForTest,
    );
  }

  try {
    final bytes = await _readCappedBytes(file, maxBytes);
    final backups = _parseBackupInserts(bytes);
    final result = await importCharacterBackupsInTransaction(
      db,
      userId: resolvedUserId,
      backups: backups,
      now: now,
      crashBeforeCommitForTest: crashBeforeCommitForTest,
    );
    developer.log(
      'character_backups import: inserted=${result.insertedCount} '
      'marker=${result.markerSet}',
      name: 'character_backups_db_import',
    );
    return result;
  } on CharacterBackupBuildStoreException catch (e) {
    developer.log(
      'character_backups import attention: ${e.message}',
      name: 'character_backups_db_import',
    );
    return importCharacterBackupsInTransaction(
      db,
      userId: resolvedUserId,
      backups: const [],
      attentionMessage: e.message,
      now: now,
    );
  } catch (e) {
    final message = 'character_backups unreadable: $e';
    developer.log(message, name: 'character_backups_db_import');
    return importCharacterBackupsInTransaction(
      db,
      userId: resolvedUserId,
      backups: const [],
      attentionMessage: message,
      now: now,
    );
  }
}

Future<Uint8List> _readCappedBytes(File file, int maxBytes) async {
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

List<AutoBackupInsert> _parseBackupInserts(Uint8List bytes) {
  final text = utf8.decode(bytes);
  if (text.trim().isEmpty) return const [];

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
  if (listRaw == null) return const [];
  if (listRaw is! List) {
    throw CharacterBackupBuildStoreException(
      'character_backups backups must be a list',
    );
  }

  final out = <AutoBackupInsert>[];
  for (final entry in listRaw) {
    if (entry is! Map) {
      throw CharacterBackupBuildStoreException(
        'character_backups entry must be an object',
      );
    }
    final record = CharacterBackupBuildRecord.fromJson(
      Map<String, dynamic>.from(
        entry.map((k, v) => MapEntry(k.toString(), v)),
      ),
    );
    final wornJson = jsonEncode(record.worn.toJson());
    out.add(
      AutoBackupInsert(
        backupId: record.id,
        name: record.name,
        createdAt: record.createdAt.isNotEmpty
            ? record.createdAt
            : DateTime.now().toUtc().toIso8601String(),
        wornLoadoutJson: wornJson,
        className: 'Warlock',
        exoticArmorName: record.exoticArmorName,
        exoticWeaponName: record.exoticWeaponName,
        subclass: <String, Object?>{
          'name': record.worn.subclass.name,
          if (record.worn.subclass.itemHash != null)
            'itemHash': record.worn.subclass.itemHash,
        },
      ),
    );
  }
  return out;
}
