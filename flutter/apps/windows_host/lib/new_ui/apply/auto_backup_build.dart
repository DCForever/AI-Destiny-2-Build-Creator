import 'dart:convert';

import 'package:destiny2_db/destiny2_db.dart';

import '../../builds_mock/builds_mock_models.dart';
import 'character_backup_build_store.dart';
import 'worn_item_identity.dart';
import 'worn_loadout.dart';

/// True when [build] was projected from an `origin=auto_backup` row.
///
/// Uses the source-line markers (not the id prefix alone) so **Save as build**
/// can promote in place: the Drift id stays `auto-backup-…` while note/loop are
/// cleared and the Auto backup badge disappears.
bool isAutoBackupBuild(MockBuild build) {
  final note = (build.note ?? '').trim();
  final loop = build.loop.trim();
  return note == kAutoBackupSourceLine || loop == kAutoBackupSourceLine;
}

/// Project a Drift library build (promoted or user) without Auto-backup markers.
MockBuild mockBuildFromLibraryBuildRecord(BuildRecord build) {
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
    } catch (_) {}
  }
  final backupKey = (build.backupId ?? '').trim().isNotEmpty
      ? build.backupId!.trim()
      : build.id.replaceFirst(kAutoBackupBuildIdPrefix, '');
  final record = CharacterBackupBuildRecord(
    id: backupKey,
    name: build.name,
    createdAt: build.backupCreatedAt ?? build.createdAt,
    worn: worn,
    exoticArmorName: build.exoticArmorName,
    exoticWeaponName: build.exoticWeaponName,
  );
  final projected = mockBuildFromCharacterBackup(record).copyWith(id: build.id);
  if (build.origin != kBuildOriginUser) return projected;
  // Promoted: clear Auto-backup markers so the badge stays gone after restart.
  // copyWith cannot clear note via null — use empty string.
  final notes = (build.notes ?? '').trim();
  return projected.copyWith(
    loop: '',
    note: notes.isEmpty ? '' : notes,
  );
}

/// Project a stored backup into an in-memory [MockBuild] for the Builds list.
MockBuild mockBuildFromCharacterBackup(CharacterBackupBuildRecord record) {
  final worn = record.worn;
  final slots = <MockSlotAssignment>[
    for (final slot in kWornArmorSlots)
      if (!worn.armorSlot(slot).isEmpty)
        MockSlotAssignment(
          slot: slot,
          setId: _setIdForArmor(worn.armorSlot(slot)),
          pieceName: _displayName(worn.armorSlot(slot)),
          isExoticSlot: false,
        ),
  ];

  // Do not guess exotic from the first armor/weapon slot — only use an
  // explicit exotic when the store record carries one (optional fields).
  final exoticArmor = (record.exoticArmorName ?? '').trim();
  final exoticWeapon = (record.exoticWeaponName ?? '').trim();
  final uses = <String>[
    for (final slot in kWornWeaponSlots)
      if (!worn.weaponSlot(slot).isEmpty)
        _displayName(worn.weaponSlot(slot)),
  ].where((n) => n.trim().toLowerCase() != exoticWeapon.toLowerCase()).toList();

  final subclassName = _displayName(worn.subclass);

  return MockBuild(
    id: '$kAutoBackupBuildIdPrefix${record.id}',
    name: record.name,
    subclass: subclassName,
    exoticArmor: exoticArmor,
    exoticWeapon: exoticWeapon,
    slots: slots,
    loop: kAutoBackupSourceLine,
    note: kAutoBackupSourceLine,
    artifact: const MockArtifact(name: '—', season: ''),
    setBonuses: const [],
    stats: const [],
    usesWeaponNames: uses,
    fragmentNames: [
      for (final f in worn.fragments)
        if (!f.isEmpty) _displayName(f),
    ],
    aspectNames: [
      for (final a in worn.aspects)
        if (!a.isEmpty) _displayName(a),
    ],
    modNames: [
      for (final m in worn.mods)
        if (!m.isEmpty) _displayName(m),
    ],
    creator: 'Generated from your character',
  );
}

String _displayName(WornItemIdentity id) {
  final n = (id.name ?? '').trim();
  if (n.isNotEmpty) return n;
  final hash = id.itemHash;
  if (hash != null && hash != 0) return 'Item $hash';
  return '';
}

String _setIdForArmor(WornItemIdentity id) {
  final n = (id.name ?? '').trim().toLowerCase();
  if (n.isEmpty) return 'set_backup';
  return 'set_${n.replaceAll(RegExp(r'[^a-z0-9]+'), '_')}';
}

/// Toast after Apply when worn gear already matched a saved build.
String applyMatchedNoBackupToast({
  required int equips,
  required int moves,
  required String matchedBuildName,
}) {
  final name = matchedBuildName.trim();
  return "Applied: $equips equips, $moves moves • Character already saved in "
      "build '$name'. Applying changes…";
}

/// Toast after Apply when a new auto-backup was written first.
String applyBackedUpToast({
  required int equips,
  required int moves,
  required String backupName,
}) {
  final name = backupName.trim();
  return 'Applied: $equips equips, $moves moves • Backed up as \'$name\'';
}

/// Equips = non-auxiliary done rows; moves estimated from auxiliary done rows.
({int equips, int moves}) applyEquipMoveCounts(
  Iterable<({bool auxiliary, bool done})> rows,
) {
  var equips = 0;
  var moves = 0;
  for (final row in rows) {
    if (!row.done) continue;
    if (row.auxiliary) {
      moves += 1;
    } else {
      equips += 1;
    }
  }
  return (equips: equips, moves: moves);
}

/// Display name used in the matched-loadout toast (exotic pair when present).
String newUiMatchedBuildLabel(MockBuild build) {
  if (isAutoBackupBuild(build)) {
    final named = build.name.trim();
    if (named.isNotEmpty) return named;
  }
  final armor = build.exoticArmor.trim();
  final weapon = build.exoticWeapon.trim();
  if (armor.isNotEmpty && weapon.isNotEmpty) return '$armor + $weapon';
  if (armor.isNotEmpty) return armor;
  if (weapon.isNotEmpty) return weapon;
  final named = build.name.trim();
  return named.isEmpty ? build.id : named;
}
