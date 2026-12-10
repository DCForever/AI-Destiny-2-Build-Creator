import 'package:destiny2_ui_flutter/destiny2_ui_flutter.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  group('destiny_official_icons', () {
    test('element maps include void official purple + CDN path', () {
      final v = officialElementVisual('void');
      expect(v, isNotNull);
      expect(v!.color.toARGB32(), 0xFFB184C5);
      expect(v.iconPath, contains('DestinyDamageTypeDefinition_'));
      expect(v.iconUrl, startsWith('https://www.bungie.net/'));
    });

    test('ammo heavy is official purple (shape differentiates from void)', () {
      final h = officialAmmoVisual('Heavy');
      expect(h, isNotNull);
      expect(h!.color.toARGB32(), 0xFFB184C5);
      expect(h.iconPath, isNotEmpty);
      expect(officialAmmoVisual('Special')!.color.toARGB32(), 0xFF7AC143);
    });

    test('weapon frame tolerates missing Frame suffix', () {
      expect(officialWeaponFrameVisual('Precision Frame'), isNotNull);
      expect(officialWeaponFrameVisual('precision'), isNotNull);
      expect(officialWeaponFrameVisual('Wave Frame')?.iconPath, isNotEmpty);
      expect(officialWeaponFrameVisual(null), isNull);
      expect(officialWeaponFrameVisual('Unknown Frame XYZ'), isNull);
    });

    test('case-insensitive element lookup', () {
      expect(officialElementVisual('Solar')?.color.toARGB32(), 0xFFF2721B);
      expect(officialElementVisual('ARC')?.color.toARGB32(), 0xFF85C5EC);
    });

    test('Armor 3.0 stat glyphs resolve for focus chips', () {
      expect(officialStatVisual('Health')?.iconPath, contains('717b8b21'));
      expect(officialStatVisual('Melee')?.iconPath, contains('fa534aca'));
      expect(officialStatVisual('Grenade')?.iconPath, contains('065cdaab'));
      expect(officialStatVisual('Super')?.iconPath, contains('585ae4ed'));
      expect(officialStatVisual('Class')?.iconPath, contains('7eb845ac'));
      expect(officialStatVisual('Weapons')?.iconPath, contains('bc69675a'));
      expect(officialStatVisual('weapons')?.iconUrl, startsWith('https://www.bungie.net/'));
      expect(officialStatVisual(null), isNull);
      expect(officialStatVisual('Unknown Stat XYZ'), isNull);
    });

    test('subclass labels map to official element icons', () {
      expect(officialElementVisual('Stormcaller')?.iconPath,
          officialElementVisual('Arc')?.iconPath);
      expect(officialElementVisual('Voidwalker')?.iconPath,
          officialElementVisual('Void')?.iconPath);
      expect(officialElementVisual('Broodweaver')?.iconPath,
          officialElementVisual('Strand')?.iconPath);
      expect(officialElementVisual('Prismatic Warlock')?.iconPath,
          officialElementVisual('Prismatic')?.iconPath);
      expect(officialElementVisual('Sunbreaker')?.iconPath,
          officialElementVisual('Solar')?.iconPath);
      expect(officialElementVisual('Unknown Subclass XYZ'), isNull);
    });

    test('kWeaponTypeOfficial maps known types; unknown → null', () {
      expect(officialWeaponTypeVisual('Pulse Rifle'), isNotNull);
      expect(
        officialWeaponTypeVisual('Pulse Rifle')!.assetPath,
        contains('pulse_rifle.svg'),
      );
      expect(officialWeaponTypeVisual('Hand Cannon'), isNotNull);
      expect(officialWeaponTypeVisual('Scout Rifle'), isNotNull);
      expect(officialWeaponTypeVisual('Submachine Gun'), isNotNull);
      expect(officialWeaponTypeVisual('smg'), isNotNull); // alias
      expect(officialWeaponTypeVisual('Linear Fusion Rifle')!.assetPath,
          contains('wire_rifle'));
      expect(officialWeaponTypeVisual('Trace Rifle')!.assetPath,
          contains('beam_weapon'));
      expect(officialWeaponTypeVisual(null), isNull);
      expect(officialWeaponTypeVisual(''), isNull);
      expect(officialWeaponTypeVisual('Unknown Type XYZ'), isNull);
      // Letter last-resort helper.
      expect(weaponTypeLetterMark('Pulse Rifle'), 'PR');
      expect(weaponTypeLetterMark('Hand Cannon'), 'HC');
      expect(weaponTypeLetterMark('Sword'), 'SW');
    });
  });
}
