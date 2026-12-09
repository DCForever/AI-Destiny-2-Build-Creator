import 'dart:convert';

import 'package:destiny2_db/destiny2_db.dart';

import 'character_backup_build_store.dart';
import 'worn_loadout.dart';

/// [CharacterBackupStoreApi] backed by Drift `origin=auto_backup` builds.
///
/// Never writes `character_backups.json` or `.bak-*` siblings.
class DbCharacterBackupStore implements CharacterBackupStoreApi {
  DbCharacterBackupStore({
    required this.db,
    required this.userId,
    this.idFactory,
  });

  final AppDatabase db;
  final int userId;
  final String Function()? idFactory;

  @override
  Future<List<CharacterBackupBuildRecord>> loadAll() async {
    final rows = await listAutoBackupBuilds(db, userId);
    final out = <CharacterBackupBuildRecord>[];
    for (final row in rows) {
      final mapped = _toRecord(row.build);
      if (mapped != null) out.add(mapped);
    }
    // Newest first (backupCreatedAt / createdAt descending).
    out.sort((a, b) => b.createdAt.compareTo(a.createdAt));
    return List<CharacterBackupBuildRecord>.unmodifiable(out);
  }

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
    final backupId = (idFactory?.call() ??
            '${now.toIso8601String().replaceAll(':', '').replaceAll('.', '')}'
                '-${now.microsecondsSinceEpoch}')
        .trim();
    if (backupId.isEmpty) {
      throw StateError('backup id factory returned empty');
    }
    final iso = now.toIso8601String();
    // Marker + duplicate checks inside the wrapper so any Drift failure still
    // becomes CharacterBackupBuildStoreException (cancels Apply).
    try {
      if (await isCharacterBackupsImportDone(db) == false) {
        // Routing should not call DB store pre-marker; fail closed.
        throw CharacterBackupBuildStoreException(
          'character_backups DB write before import marker',
        );
      }
      final existing = await getBuildByBackupId(db, backupId);
      if (existing != null) {
        throw CharacterBackupBuildStoreException(
          'duplicate backup id: $backupId',
        );
      }
      await insertAutoBackupBuild(
        db,
        userId,
        AutoBackupInsert(
          backupId: backupId,
          name: trimmed,
          createdAt: iso,
          wornLoadoutJson: jsonEncode(worn.toJson()),
          className: 'Warlock',
          exoticArmorName: exoticArmorName?.trim().isEmpty == true
              ? null
              : exoticArmorName?.trim(),
          exoticWeaponName: exoticWeaponName?.trim().isEmpty == true
              ? null
              : exoticWeaponName?.trim(),
          subclass: <String, Object?>{
            'name': worn.subclass.name,
            if (worn.subclass.itemHash != null)
              'itemHash': worn.subclass.itemHash,
          },
        ),
        now: iso,
      );
    } on CharacterBackupBuildStoreException {
      rethrow;
    } catch (e) {
      throw CharacterBackupBuildStoreException(
        'character_backups DB write failed: $e',
      );
    }

    return CharacterBackupBuildRecord(
      id: backupId,
      name: trimmed,
      createdAt: iso,
      worn: worn,
      exoticArmorName: exoticArmorName?.trim(),
      exoticWeaponName: exoticWeaponName?.trim(),
    );
  }
}

/// Routes to DB store after import marker; otherwise the JSON file store.
class RoutingCharacterBackupStore implements CharacterBackupStoreApi {
  RoutingCharacterBackupStore({
    required this.db,
    required this.userId,
    required this.fileStore,
    CharacterBackupStoreApi? dbStore,
  }) : _dbStore = dbStore ??
            DbCharacterBackupStore(
              db: db,
              userId: userId,
            );

  final AppDatabase db;
  final int userId;
  final CharacterBackupStoreApi fileStore;
  final CharacterBackupStoreApi _dbStore;

  Future<CharacterBackupStoreApi> _active() async {
    if (await isCharacterBackupsImportDone(db)) return _dbStore;
    return fileStore;
  }

  @override
  Future<List<CharacterBackupBuildRecord>> loadAll() async {
    final store = await _active();
    return store.loadAll();
  }

  @override
  Future<CharacterBackupBuildRecord> saveBackup({
    required String name,
    required WornLoadout worn,
    DateTime? createdAt,
    String? exoticArmorName,
    String? exoticWeaponName,
  }) async {
    final store = await _active();
    return store.saveBackup(
      name: name,
      worn: worn,
      createdAt: createdAt,
      exoticArmorName: exoticArmorName,
      exoticWeaponName: exoticWeaponName,
    );
  }
}

CharacterBackupBuildRecord? _toRecord(BuildRecord build) {
  final backupId = (build.backupId ?? '').trim();
  if (backupId.isEmpty) return null;
  WornLoadout worn = const WornLoadout();
  final raw = build.wornLoadoutJson;
  if (raw != null && raw.trim().isNotEmpty) {
    try {
      final decoded = jsonDecode(raw);
      if (decoded is Map) {
        worn = WornLoadout.fromJson(
          Map<String, dynamic>.from(
            decoded.map((k, v) => MapEntry(k.toString(), v)),
          ),
        );
      }
    } catch (_) {
      // Keep empty worn; still surface the backup row.
    }
  }
  return CharacterBackupBuildRecord(
    id: backupId,
    name: build.name,
    createdAt: build.backupCreatedAt ?? build.createdAt,
    worn: worn,
    exoticArmorName: build.exoticArmorName,
    exoticWeaponName: build.exoticWeaponName,
  );
}
