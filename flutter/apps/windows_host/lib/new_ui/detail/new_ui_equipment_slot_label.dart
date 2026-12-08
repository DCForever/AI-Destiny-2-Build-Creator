import 'package:destiny2_domain/destiny2_domain.dart';

/// Display label for an equipment slot (mockup / gap / Fill In dry run).
///
/// Armor: Helmet, Arms, Chest, Legs, Class.
/// Weapons: Kinetic, Energy, Power.
String newUiEquipmentSlotLabel(EquipmentSlot slot) {
  switch (slot) {
    case EquipmentSlot.helmet:
      return 'Helmet';
    case EquipmentSlot.arms:
      return 'Arms';
    case EquipmentSlot.chest:
      return 'Chest';
    case EquipmentSlot.legs:
      return 'Legs';
    case EquipmentSlot.classItem:
      return 'Class';
    case EquipmentSlot.primary:
      return 'Kinetic';
    case EquipmentSlot.special:
      return 'Energy';
    case EquipmentSlot.heavy:
      return 'Power';
    case EquipmentSlot.exoticWeapon:
      return 'Power';
    case EquipmentSlot.exoticArmor:
      return 'Exotic armor';
  }
}

/// Display label from a wire / mock slot string (saved-plan rows).
String newUiEquipmentSlotLabelFromWire(String wire) {
  final s = wire.trim().toLowerCase();
  switch (s) {
    case 'helmet':
      return 'Helmet';
    case 'arms':
      return 'Arms';
    case 'chest':
      return 'Chest';
    case 'legs':
      return 'Legs';
    case 'class_item':
    case 'classitem':
    case 'class':
      return 'Class';
    case 'primary':
    case 'kinetic':
      return 'Kinetic';
    case 'special':
    case 'energy':
      return 'Energy';
    case 'heavy':
    case 'power':
    case 'exotic_weapon':
      return 'Power';
    case 'exotic_armor':
      return 'Exotic armor';
    default:
      final parsed = EquipmentSlot.tryParse(s);
      if (parsed != null) return newUiEquipmentSlotLabel(parsed);
      return wire.trim().isEmpty ? wire : wire.trim();
  }
}
