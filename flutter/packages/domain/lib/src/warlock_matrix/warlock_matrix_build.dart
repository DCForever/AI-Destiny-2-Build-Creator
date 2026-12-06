import 'solipsism_flag.dart';

/// One community Warlock build from the local matrix file.
class WarlockMatrixBuild {
  const WarlockMatrixBuild({
    required this.exoticName,
    required this.subclassKey,
    required this.name,
    this.creator,
    this.dimLink,
    this.armorSetProposal,
    this.armorSetReason,
    this.loop,
    this.does,
    this.note,
    this.youtubeUrl,
    this.aspectNames = const [],
    this.fragmentNames = const [],
    this.modNames = const [],
    this.isWeaponExotic = false,
  });

  /// Exotic key the build is filed under.
  final String exoticName;

  /// Matrix subclass key (`solar`, `prismatic`, …).
  final String subclassKey;

  /// Build title from the matrix.
  final String name;

  /// Optional author label.
  final String? creator;

  /// Optional `dim.gg/…` share URL from the matrix `dim` field.
  final String? dimLink;

  /// Mario's free-text armor set proposal (`armor_set_proposal`), when present.
  final String? armorSetProposal;

  /// Mario's free-text reason (`armor_set_reason`), when present.
  final String? armorSetReason;

  /// Mario's gameplay loop text (`loop`), when present.
  final String? loop;

  /// Mario's build summary text (`does`), when present.
  final String? does;

  /// Mario's build note text (`note`), when present.
  final String? note;

  /// Optional YouTube source URL from the matrix `youtube` field.
  final String? youtubeUrl;

  /// Optional aspect names when present on the matrix / enriched row.
  final List<String> aspectNames;

  /// Optional fragment names when present on the matrix / enriched row.
  final List<String> fragmentNames;

  /// Optional armor mod names when present on the matrix / enriched row.
  final List<String> modNames;

  /// True when the row came from `weapons.cells` (exotic weapon filing).
  final bool isWeaponExotic;

  /// False when [subclassKey] is empty or not one of the six known keys.
  bool get subclassRecognized => isKnownWarlockSubclass(subclassKey);

  /// Solipsism paired with a known subclass other than Prismatic.
  ///
  /// Unresolved subclasses are not reported as this mismatch.
  bool get solipsismNotPrismatic =>
      subclassRecognized &&
      isSolipsismNotPrismatic(
        exoticName: exoticName,
        subclassKey: subclassKey,
      );
}

/// Title-case label for a matrix subclass key.
String warlockSubclassLabel(String subclassKey) {
  final trimmed = subclassKey.trim();
  if (trimmed.isEmpty) return trimmed;
  return trimmed[0].toUpperCase() + trimmed.substring(1).toLowerCase();
}
