import '../../builds_mock/builds_mock_models.dart';
import 'new_ui_weapons_tab.dart';

/// Map New UI Weapons slot label → MockBuild combat wire name.
String? wireForNewUiWeaponSlotLabel(String label) {
  switch (label.trim().toLowerCase()) {
    case 'kinetic':
      return 'primary';
    case 'energy':
      return 'special';
    case 'power':
      return 'heavy';
    case 'primary':
    case 'special':
    case 'heavy':
      return label.trim().toLowerCase();
    default:
      return null;
  }
}

/// Draft-only apply of a Weapons-tab recommendation onto [build].
///
/// Returns null when the row cannot be added (not owned / already named pin /
/// unknown slot). Never touches Bungie inventory.
MockBuild? applyWeaponRecommendationToDraft({
  required MockBuild build,
  required NewUiWeaponRecommendation rec,
}) {
  if (!rec.canAdd) return null;
  final wire = wireForNewUiWeaponSlotLabel(rec.slot);
  if (wire == null) return null;
  final name = rec.name.trim();
  if (name.isEmpty) return null;

  final slotByWire = <String, MockSlotAssignment>{
    for (final s in build.slots) s.slot: s,
  };
  final existing = slotByWire[wire];
  if (existing != null && existing.pieceName.trim().isNotEmpty) {
    return null;
  }
  slotByWire[wire] = MockSlotAssignment(
    slot: wire,
    setId: existing?.setId ?? (rec.isExotic ? 'exotic_weapon' : 'weapon'),
    pieceName: name,
    isExoticSlot: rec.isExotic,
    filledIn: true,
  );

  var updated = build.copyWith(
    slots: List<MockSlotAssignment>.unmodifiable(slotByWire.values),
  );
  if (rec.isExotic && build.exoticWeapon.trim().isEmpty) {
    updated = updated.copyWith(
      exoticWeapon: name,
      exoticWeaponSlot: wire,
    );
  }
  return updated;
}
