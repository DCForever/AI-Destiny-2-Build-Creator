import 'package:destiny2_ui_flutter/destiny2_ui_flutter.dart';
import 'package:flutter/material.dart';

/// Armor 3.0 / ability-category glyphs for new-UI focus chips.
///
/// Paths from DestinyStatDefinition (canonical = lowest manifest index per
/// name). Same source Next `indexAbilityCategoryStatIcons` uses. Kept under
/// `lib/new_ui/` so Builds chrome can ship without widening the shared
/// ui_flutter allowlist.
const Map<String, DestinyOfficialVisual> kNewUiStatOfficial = {
  'health': DestinyOfficialVisual(
    iconPath:
        '/common/destiny2_content/icons/717b8b218cc14325a54869bef21d2964.png',
    color: Color(0xFFB4B4BE),
  ),
  'melee': DestinyOfficialVisual(
    iconPath:
        '/common/destiny2_content/icons/fa534aca76d7f2d7e7b4ba4df4271b42.png',
    color: Color(0xFFB4B4BE),
  ),
  'grenade': DestinyOfficialVisual(
    iconPath:
        '/common/destiny2_content/icons/065cdaabef560e5808e821cefaeaa22c.png',
    color: Color(0xFFB4B4BE),
  ),
  'super': DestinyOfficialVisual(
    iconPath:
        '/common/destiny2_content/icons/585ae4ede9c3da96b34086fccccdc8cd.png',
    color: Color(0xFFB4B4BE),
  ),
  'class': DestinyOfficialVisual(
    iconPath:
        '/common/destiny2_content/icons/7eb845acb5b3a4a9b7e0b2f05f5c43f1.png',
    color: Color(0xFFB4B4BE),
  ),
  'weapons': DestinyOfficialVisual(
    iconPath:
        '/common/destiny2_content/icons/bc69675acdae9e6b9a68a02fb4d62e07.png',
    color: Color(0xFFB4B4BE),
  ),
};

/// Official Armor 3.0 stat visual for focus chips, or null if unknown.
DestinyOfficialVisual? newUiOfficialStatVisual(String? statLabel) {
  if (statLabel == null || statLabel.trim().isEmpty) return null;
  return kNewUiStatOfficial[statLabel.trim().toLowerCase()];
}
