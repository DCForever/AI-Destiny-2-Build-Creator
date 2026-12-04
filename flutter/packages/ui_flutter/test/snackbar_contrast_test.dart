import 'package:destiny2_ui_flutter/destiny2_ui_flutter.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

/// WCAG relative-luminance contrast ratio (1–21).
double _contrastRatio(Color foreground, Color background) {
  final a = foreground.computeLuminance();
  final b = background.computeLuminance();
  final lighter = a > b ? a : b;
  final darker = a > b ? b : a;
  return (lighter + 0.05) / (darker + 0.05);
}

Future<void> _pumpUndoToast(
  WidgetTester tester, {
  required ThemeData theme,
}) async {
  await tester.pumpWidget(
    MaterialApp(
      theme: theme,
      home: Scaffold(
        body: Builder(
          builder: (context) {
            return TextButton(
              key: const Key('show_toast'),
              onPressed: () {
                ScaffoldMessenger.of(context).showSnackBar(
                  SnackBar(
                    key: const Key('builds_optimize_toast'),
                    content: const Text(
                      'Optimized with result #1 · Undo available briefly',
                    ),
                    action: SnackBarAction(
                      key: const Key('builds_optimize_toast_undo'),
                      label: 'Undo',
                      onPressed: () {},
                    ),
                  ),
                );
              },
              child: const Text('Show'),
            );
          },
        ),
      ),
    ),
  );
  await tester.tap(find.byKey(const Key('show_toast')));
  await tester.pumpAndSettle();
}

void main() {
  testWidgets(
    'light SnackBar binds inverse roles and meets 4.5:1 contrast',
    (tester) async {
      final theme = buildFlapThemeBase(brightness: Brightness.light);
      final scheme = theme.colorScheme;
      final snack = theme.snackBarTheme;

      expect(snack.backgroundColor, scheme.inverseSurface);
      expect(snack.contentTextStyle?.color, scheme.onInverseSurface);
      expect(snack.actionTextColor, scheme.inversePrimary);

      expect(
        _contrastRatio(scheme.onInverseSurface, scheme.inverseSurface),
        greaterThanOrEqualTo(4.5),
      );
      expect(
        _contrastRatio(scheme.inversePrimary, scheme.inverseSurface),
        greaterThanOrEqualTo(4.5),
      );

      await _pumpUndoToast(tester, theme: theme);
      expect(find.byKey(const Key('builds_optimize_toast')), findsOneWidget);
      expect(
        find.byKey(const Key('builds_optimize_toast_undo')),
        findsOneWidget,
      );
      expect(find.text('Undo'), findsOneWidget);
    },
  );

  testWidgets(
    'dark SnackBar binds inverse roles and meets 4.5:1 contrast',
    (tester) async {
      final theme = buildFlapThemeBase(brightness: Brightness.dark);
      final scheme = theme.colorScheme;
      final snack = theme.snackBarTheme;

      expect(snack.backgroundColor, scheme.inverseSurface);
      expect(snack.contentTextStyle?.color, scheme.onInverseSurface);
      expect(snack.actionTextColor, scheme.inversePrimary);

      expect(
        _contrastRatio(scheme.onInverseSurface, scheme.inverseSurface),
        greaterThanOrEqualTo(4.5),
      );
      expect(
        _contrastRatio(scheme.inversePrimary, scheme.inverseSurface),
        greaterThanOrEqualTo(4.5),
      );

      await _pumpUndoToast(tester, theme: theme);
      expect(find.byKey(const Key('builds_optimize_toast')), findsOneWidget);
      expect(
        find.byKey(const Key('builds_optimize_toast_undo')),
        findsOneWidget,
      );
      expect(find.text('Undo'), findsOneWidget);
    },
  );
}
