import 'package:destiny2_ui_tokens/destiny2_ui_tokens.dart';
import 'package:flutter/material.dart';

import 'fixtures.dart';

/// Shared mockup palette helpers (fixture renders only).
class RedesignPalette {
  RedesignPalette._(this.tokens);

  factory RedesignPalette.light() => RedesignPalette._(FlapColorTokens.light);
  factory RedesignPalette.darkGallery() =>
      RedesignPalette._(FlapColorTokens.dark);

  final FlapColorTokens tokens;

  Color get bg => Color(tokens.background);
  Color get surface => Color(tokens.surface);
  Color get raised => Color(tokens.surfaceRaised);
  Color get fg => Color(tokens.foreground);
  Color get muted => Color(tokens.muted);
  Color get accent => Color(tokens.accent);
  Color get line => Color(tokens.line);
  Color get danger => Color(tokens.danger);
  Color get success => Color(tokens.success);
  Color get warning => Color(tokens.warning);

  Color elementColor(MockElement e) {
    switch (e) {
      case MockElement.solar:
        return Color(tokens.elementSolar);
      case MockElement.void_:
        return Color(tokens.elementVoid);
      case MockElement.arc:
        return Color(tokens.elementArc);
      case MockElement.strand:
        return Color(tokens.elementStrand);
      case MockElement.stasis:
        return Color(tokens.elementStasis);
      case MockElement.prismatic:
        return Color(tokens.elementPrismatic);
    }
  }

  ThemeData theme() {
    return ThemeData(
      useMaterial3: true,
      brightness: tokens == FlapColorTokens.dark
          ? Brightness.dark
          : Brightness.light,
      fontFamily: 'Roboto',
      scaffoldBackgroundColor: bg,
      colorScheme: ColorScheme(
        brightness: tokens == FlapColorTokens.dark
            ? Brightness.dark
            : Brightness.light,
        primary: accent,
        onPrimary: tokens == FlapColorTokens.dark ? bg : surface,
        secondary: muted,
        onSecondary: fg,
        error: danger,
        onError: surface,
        surface: surface,
        onSurface: fg,
      ),
      textTheme: const TextTheme(
        bodyMedium: TextStyle(fontFamily: 'Roboto', fontSize: 13),
        titleMedium: TextStyle(
          fontFamily: 'Roboto',
          fontSize: 15,
          fontWeight: FontWeight.w600,
        ),
        titleLarge: TextStyle(
          fontFamily: 'Roboto',
          fontSize: 20,
          fontWeight: FontWeight.w700,
        ),
        labelLarge: TextStyle(
          fontFamily: 'Roboto',
          fontSize: 13,
          fontWeight: FontWeight.w600,
        ),
      ),
      splashFactory: NoSplash.splashFactory,
    );
  }
}
