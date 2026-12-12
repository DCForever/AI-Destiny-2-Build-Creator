/// Neon Network type faces (Orbitron bundled · Inter / JetBrains via [google_fonts]).
///
/// Token family names live in [destiny2_ui_tokens]; this file loads real faces
/// for Flutter hosts. Orbitron is declared in this package's `fonts:` (no
/// runtime fetch). Web/Jaspr loads the same stacks via Google Fonts CSS.
library;

import 'package:destiny2_ui_tokens/destiny2_ui_tokens.dart';
import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';

/// Disables google_fonts HTTP fetches (Orbitron is bundled; Inter / JetBrains
/// Mono must be present under the host's `assets/google_fonts/`).
///
/// Call once after [WidgetsFlutterBinding.ensureInitialized] in host mains.
void configureOfflineNeonFonts() {
  GoogleFonts.config.allowRuntimeFetching = false;
}

/// Display / module titles (bundled Orbitron — see package `fonts:`).
TextStyle neonDisplay({
  Color? color,
  double? fontSize,
  FontWeight? fontWeight,
  double? letterSpacing,
  FontStyle? fontStyle,
  TextDecoration? decoration,
  double? height,
}) {
  return TextStyle(
    fontFamily: kFontDisplay,
    color: color,
    fontSize: fontSize ?? kTypeHeadline.fontSize,
    fontWeight: fontWeight ?? FontWeight.w600,
    letterSpacing: letterSpacing ?? kTypeHeadline.letterSpacing,
    fontStyle: fontStyle,
    decoration: decoration,
    height: height,
  );
}

/// Body / UI (Inter).
TextStyle neonBody({
  Color? color,
  double? fontSize,
  FontWeight? fontWeight,
  double? letterSpacing,
  FontStyle? fontStyle,
  TextDecoration? decoration,
  double? height,
}) {
  final bundledWeight = (fontWeight?.index ?? 0) >= FontWeight.w500.index
      ? FontWeight.w500
      : FontWeight.w400;
  return GoogleFonts.inter(
    color: color,
    fontSize: fontSize ?? kTypeBody.fontSize,
    fontWeight: bundledWeight,
    letterSpacing: letterSpacing,
    fontStyle: FontStyle.normal,
    decoration: decoration,
    height: height,
  );
}

/// Mono metrics / IDs (JetBrains Mono) with tabular figures by default.
TextStyle neonMono({
  Color? color,
  double? fontSize,
  FontWeight? fontWeight,
  double? letterSpacing,
  FontStyle? fontStyle,
  TextDecoration? decoration,
  double? height,
  bool tabular = true,
}) {
  final bundledWeight = (fontWeight?.index ?? 0) >= FontWeight.w600.index
      ? FontWeight.w600
      : FontWeight.w400;
  return GoogleFonts.jetBrainsMono(
    color: color,
    fontSize: fontSize ?? kTypeTally.fontSize,
    fontWeight: bundledWeight,
    letterSpacing: letterSpacing,
    fontStyle: FontStyle.normal,
    decoration: decoration,
    height: height,
    fontFeatures: tabular
        ? const [FontFeature.tabularFigures()]
        : null,
  );
}

/// Full Neon [TextTheme] over void/surface colors.
TextTheme neonTextTheme({
  required Color onSurface,
  required Color muted,
}) {
  return TextTheme(
    titleLarge: neonDisplay(
      color: onSurface,
      fontSize: kTypeHeadline.fontSize,
      letterSpacing: kTypeHeadline.letterSpacing,
    ),
    titleMedium: neonDisplay(
      color: onSurface,
      fontSize: kTypeTitle.fontSize,
      letterSpacing: kTypeTitle.letterSpacing,
    ),
    titleSmall: neonDisplay(
      color: onSurface,
      fontSize: kTypeLabel.fontSize,
      letterSpacing: kTypeLabel.letterSpacing,
    ),
    bodyLarge: neonBody(color: onSurface, fontSize: kTypeBody.fontSize),
    bodyMedium: neonBody(color: onSurface, fontSize: 14),
    bodySmall: neonBody(color: muted, fontSize: 12),
    labelLarge: neonDisplay(
      color: onSurface,
      fontSize: kTypeLabel.fontSize,
      letterSpacing: kTypeLabel.letterSpacing,
    ),
    labelMedium: neonBody(color: onSurface, fontSize: 12, fontWeight: FontWeight.w500),
    labelSmall: neonDisplay(
      color: muted,
      fontSize: kTypeLabelXs.fontSize,
      letterSpacing: kTypeLabelXs.letterSpacing,
    ),
  );
}

/// Resolved family names (for ThemeData.fontFamily).
String get neonBodyFontFamily => GoogleFonts.inter(
      fontWeight: FontWeight.w400,
      fontStyle: FontStyle.normal,
    ).fontFamily ??
    kFontBody;
String get neonDisplayFontFamily => kFontDisplay;
String get neonMonoFontFamily =>
    GoogleFonts.jetBrainsMono(
      fontWeight: FontWeight.w400,
      fontStyle: FontStyle.normal,
    ).fontFamily ??
    kFontMono;
