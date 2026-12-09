import 'package:destiny2_ui_flutter/destiny2_ui_flutter.dart';
import 'package:flutter/material.dart';

/// Pin Inter (body) on Material button labels — Orbitron labelLarge is tofu
/// in flutter_tester goldens. Prefer [neonBody] so the face actually loads.
TextStyle newUiButtonLabelStyle(
  BuildContext context, {
  required Color color,
}) {
  return neonBody(
    color: color,
    fontSize: 12.5,
    fontWeight: FontWeight.w500,
    letterSpacing: 0,
    height: 1.1,
  );
}

/// JetBrains Mono for path / count mono text (not the CSS generic `monospace`).
///
/// Uses [neonMono] so google_fonts actually loads the bundled face (setting
/// [neonMonoFontFamily] alone can still tofu in flutter_tester goldens).
TextStyle newUiMonoStyle(
  BuildContext context, {
  required Color color,
  double fontSize = 12,
}) {
  return neonMono(
    color: color,
    fontSize: fontSize,
    height: 1.2,
  );
}

ButtonStyle newUiOutlinedButtonStyle(
  BuildContext context, {
  required Color foreground,
  required Color border,
}) {
  return OutlinedButton.styleFrom(
    foregroundColor: foreground,
    textStyle: newUiButtonLabelStyle(context, color: foreground),
    side: BorderSide(color: border),
    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(2)),
  );
}

ButtonStyle newUiFilledButtonStyle(
  BuildContext context, {
  required Color background,
  required Color foreground,
  Color? disabledBackground,
}) {
  return FilledButton.styleFrom(
    backgroundColor: background,
    foregroundColor: foreground,
    disabledBackgroundColor: disabledBackground,
    textStyle: newUiButtonLabelStyle(context, color: foreground),
    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(2)),
  );
}
