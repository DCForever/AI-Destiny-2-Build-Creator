import 'package:destiny2_ui_flutter/destiny2_ui_flutter.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

/// WCAG relative-luminance contrast ratio (1–21).
double _contrastRatio(Color foreground, Color background) {
  final lighter = foreground.computeLuminance();
  final darker = background.computeLuminance();
  final l1 = lighter > darker ? lighter : darker;
  final l2 = lighter > darker ? darker : lighter;
  return (l1 + 0.05) / (l2 + 0.05);
}

void main() {
  group('SnackBar Undo toast contrast', () {
    for (final brightness in [Brightness.light, Brightness.dark]) {
      testWidgets(
        'text and Undo action meet 4.5:1 on toast background ($brightness)',
        (tester) async {
          final theme = buildFlapThemeBase(brightness: brightness);
          const contentLabel = 'Optimized with result #1 · Undo available briefly';
          const actionLabel = 'Undo';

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
                            content: const Text(contentLabel),
                            action: SnackBarAction(
                              key: const Key('builds_optimize_toast_undo'),
                              label: actionLabel,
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

          final snackBar = tester.widget<SnackBar>(
            find.byKey(const Key('builds_optimize_toast')),
          );
          final background = snackBar.backgroundColor ??
              theme.snackBarTheme.backgroundColor ??
              theme.colorScheme.inverseSurface;

          final contentText = tester.widget<Text>(find.text(contentLabel));
          final contentColor = contentText.style?.color ??
              theme.snackBarTheme.contentTextStyle?.color ??
              theme.colorScheme.onInverseSurface;

          // SnackBarAction paints via TextButton; resolve its foreground.
          final actionButton = tester.widget<TextButton>(
            find.descendant(
              of: find.byKey(const Key('builds_optimize_toast_undo')),
              matching: find.byType(TextButton),
            ),
          );
          final actionColor =
              actionButton.style?.foregroundColor?.resolve(const {}) ??
                  theme.snackBarTheme.actionTextColor ??
                  theme.colorScheme.inversePrimary;

          expect(
            _contrastRatio(contentColor, background),
            greaterThanOrEqualTo(4.5),
            reason: '$brightness content $contentColor on $background',
          );
          expect(
            _contrastRatio(actionColor, background),
            greaterThanOrEqualTo(4.5),
            reason: '$brightness action $actionColor on $background',
          );
        },
      );
    }
  });
}
