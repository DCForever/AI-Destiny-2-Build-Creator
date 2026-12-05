import 'package:destiny2_ui_tokens/destiny2_ui_tokens.dart';
import 'package:flutter/material.dart';

import 'fixtures.dart';

/// Option C tokens — **derived from the live Builds mock grid**, not a new look.
///
/// Source of truth:
/// - Colors: [FlapColorTokens] light (Neutral stage) / dark (Neutral charcoal)
/// - Spacing: Flap board scale (4/8/10/12/16…)
/// - Radius: [kFlapRadius] = 0 (square chrome); status tags may use pill
/// - Borders: [kFlapRuleThickness] hairlines
/// - Type roles: display labels (ALL CAPS + tracking), body, mono metrics
///
/// Every Option C mockup reads only these tokens via [OptionCScope].
class OptionCTokens {
  const OptionCTokens._(this.flap);

  final FlapColorTokens flap;

  static const light = OptionCTokens._(FlapColorTokens.light);
  static const dark = OptionCTokens._(FlapColorTokens.dark);

  bool get isDark => flap == FlapColorTokens.dark;
  Brightness get brightness =>
      isDark ? Brightness.dark : Brightness.light;

  // —— Colors (exact Flap ints) ——
  Color get bg => Color(flap.background);
  Color get surface => Color(flap.surface);
  Color get surfaceRaised => Color(flap.surfaceRaised);
  Color get fg => Color(flap.foreground);
  Color get muted => Color(flap.muted);
  Color get accent => Color(flap.accent);
  Color get accentDim => Color(flap.accentDim);
  Color get line => Color(flap.line);
  Color get lineStrong => Color(flap.lineStrong);
  Color get danger => Color(flap.danger);
  Color get success => Color(flap.success);
  Color get warning => Color(flap.warning);

  Color get onAccent => isDark ? bg : surface;
  Color get hover => accentDim;
  Color get selectedWash => accentDim;

  /// Tag text ink — Flap warning gold fails AA on light surface; darken for tags.
  /// Stat *bars* still use [warning] (matches Builds grid gold fill).
  Color get statusWarnText =>
      isDark ? warning : const Color(0xFF8A5A00);

  Color elementColor(MockElement e) {
    switch (e) {
      case MockElement.solar:
        return Color(flap.elementSolar);
      case MockElement.void_:
        return Color(flap.elementVoid);
      case MockElement.arc:
        return Color(flap.elementArc);
      case MockElement.strand:
        return Color(flap.elementStrand);
      case MockElement.stasis:
        return Color(flap.elementStasis);
      case MockElement.prismatic:
        return Color(flap.elementPrismatic);
    }
  }

  // —— Layout (from Flap board / Builds grid) ——
  static const double space2 = kSpace2;
  static const double space4 = kSpace4;
  static const double space6 = kSpace6;
  static const double space8 = kSpace8;
  static const double space10 = kSpace10;
  static const double space12 = kSpace12;
  static const double space16 = kSpace16;
  static const double space24 = kSpace24;
  static const double rule = kFlapRuleThickness;
  static const double radius = kFlapRadius; // 0 — square
  static const double tagPill = 999; // matches BuildsMock _Tag only
  static const double railWidth = 72;
  static const double cardHeight = 172;
  static const int gridColumns = 4;
  static const double cardPad = 10; // compact tile padding in loadout card

  // —— Type (Builds grid sizes) ——
  static const double typeLabel = 9; // ARMOR / WEAPONS / STATS caps
  static const double typeTag = 10;
  static const double typeMono = 11;
  static const double typeTitle = 12;
  static const double typeBody = 13;
  static const double typeHero = 18;

  TextStyle displayLabel({Color? color}) => TextStyle(
        fontFamily: 'Orbitron',
        fontSize: typeLabel,
        fontWeight: FontWeight.w600,
        letterSpacing: 1,
        color: color ?? muted,
      );

  TextStyle body({
    Color? color,
    double fontSize = typeBody,
    FontWeight weight = FontWeight.w400,
  }) =>
      TextStyle(
        fontFamily: 'Inter',
        fontSize: fontSize,
        fontWeight: weight,
        color: color ?? fg,
      );

  TextStyle title({Color? color, double fontSize = typeTitle}) => TextStyle(
        fontFamily: 'Inter',
        fontSize: fontSize,
        fontWeight: FontWeight.w600,
        color: color ?? fg,
      );

  TextStyle mono({Color? color, double fontSize = typeMono}) => TextStyle(
        fontFamily: 'JetBrainsMono',
        fontSize: fontSize,
        fontWeight: FontWeight.w400,
        color: color ?? muted,
        fontFeatures: const [FontFeature.tabularFigures()],
      );

  ThemeData theme() {
    return ThemeData(
      useMaterial3: true,
      brightness: brightness,
      fontFamily: 'Inter',
      scaffoldBackgroundColor: bg,
      splashFactory: NoSplash.splashFactory,
      colorScheme: ColorScheme(
        brightness: brightness,
        primary: accent,
        onPrimary: onAccent,
        secondary: muted,
        onSecondary: fg,
        error: danger,
        onError: surface,
        surface: surface,
        onSurface: fg,
      ),
      cardTheme: CardThemeData(
        color: surfaceRaised,
        elevation: 0,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(radius),
          side: BorderSide(color: line, width: rule),
        ),
      ),
    );
  }
}

class OptionCScope extends InheritedWidget {
  const OptionCScope({
    super.key,
    required this.tokens,
    required super.child,
  });

  final OptionCTokens tokens;

  static OptionCTokens of(BuildContext context) {
    final scope = context.dependOnInheritedWidgetOfExactType<OptionCScope>();
    assert(scope != null, 'OptionCScope missing');
    return scope!.tokens;
  }

  @override
  bool updateShouldNotify(OptionCScope oldWidget) =>
      tokens != oldWidget.tokens;
}
