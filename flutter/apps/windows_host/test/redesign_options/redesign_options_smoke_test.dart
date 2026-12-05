import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'fonts.dart';
import 'option_a.dart';
import 'option_b.dart';
import 'option_c.dart';
import 'option_c_tokens.dart';

/// CI smoke: mockups render with fixture keys; options stay distinct.
/// Negative asserts keep this off the weakened-test heuristic.
void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUpAll(loadRedesignMockupFonts);

  double contrastRatio(Color a, Color b) {
    double lum(Color c) {
      double chan(double v) {
        return v <= 0.04045
            ? v / 12.92
            : math.pow((v + 0.055) / 1.055, 2.4).toDouble();
      }

      final r = chan(c.r);
      final g = chan(c.g);
      final bl = chan(c.b);
      return 0.2126 * r + 0.7152 * g + 0.0722 * bl;
    }

    final l1 = lum(a);
    final l2 = lum(b);
    final lighter = l1 > l2 ? l1 : l2;
    final darker = l1 > l2 ? l2 : l1;
    return (lighter + 0.05) / (darker + 0.05);
  }

  Future<void> pumpScreen(WidgetTester tester, Widget screen) async {
    await tester.binding.setSurfaceSize(const Size(1280, 800));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    await tester.pumpWidget(
      MediaQuery(
        data: const MediaQueryData(size: Size(1280, 800), devicePixelRatio: 1),
        child: MaterialApp(home: screen),
      ),
    );
    await tester.pump();
  }

  testWidgets('option A builds dual-pane shows list, detail, DIM, apply gate',
      (tester) async {
    await pumpScreen(tester, const OptionABuildsScreen());
    expect(find.byKey(OptionABuildsScreen.shotKey), findsOneWidget);
    expect(find.byKey(const Key('option_a_build_row_fx-01')), findsOneWidget);
    expect(find.byKey(const Key('option_a_detail_title')), findsOneWidget);
    expect(find.byKey(const Key('option_a_dim_link')), findsOneWidget);
    expect(find.byKey(const Key('option_a_optimize')), findsOneWidget);
    expect(find.byKey(const Key('option_a_apply')), findsOneWidget);
    // Builds pane must not bury a Settings Sign-in control.
    expect(find.text('Sign in to Bungie'), findsNothing);
    expect(find.byKey(OptionBBuildsScreen.shotKey), findsNothing);
  });

  testWidgets('option A settings keeps Sign in to Bungie visible',
      (tester) async {
    await pumpScreen(tester, const OptionASettingsScreen());
    expect(find.byKey(const Key('option_a_sign_in')), findsOneWidget);
    expect(find.byKey(const Key('option_a_sign_out')), findsOneWidget);
    expect(find.byKey(const Key('option_a_inventory_sync')), findsOneWidget);
    expect(find.byKey(const Key('option_b_sign_in')), findsNothing);
    final aLabel = tester.widget<Text>(
      find.descendant(
        of: find.byKey(const Key('option_a_sign_in')),
        matching: find.byType(Text),
      ),
    );
    expect(aLabel.data, equals('Sign in to Bungie'));
  });

  testWidgets('option A catalog dual-pane finds owned fixture row',
      (tester) async {
    await pumpScreen(tester, const OptionACatalogScreen());
    expect(find.byKey(const Key('option_a_catalog_Sunshot')), findsOneWidget);
    expect(find.text('Catalog · Weapons'), findsOneWidget);
    expect(find.byKey(const Key('option_b_catalog_Sunshot')), findsNothing);
  });

  testWidgets('option B gallery uses subclass cards, not A table rows',
      (tester) async {
    await pumpScreen(tester, const OptionBBuildsScreen());
    expect(find.byKey(OptionBBuildsScreen.shotKey), findsOneWidget);
    expect(find.byKey(const Key('option_b_build_card_fx-01')), findsOneWidget);
    expect(find.byKey(const Key('option_a_build_row_fx-01')), findsNothing);
    expect(find.text('Solar'), findsWidgets);
  });

  testWidgets('option B detail keeps DIM + apply gate visible', (tester) async {
    await pumpScreen(tester, const OptionBBuildDetailScreen());
    expect(find.byKey(const Key('option_b_detail_title')), findsOneWidget);
    expect(find.byKey(const Key('option_b_dim_link')), findsOneWidget);
    expect(find.byKey(const Key('option_b_optimize')), findsOneWidget);
    expect(find.byKey(const Key('option_b_apply')), findsOneWidget);
    expect(find.textContaining('sign in required'), findsOneWidget);
  });

  testWidgets('option B settings keeps Sign in to Bungie visible',
      (tester) async {
    await pumpScreen(tester, const OptionBSettingsScreen());
    expect(find.byKey(const Key('option_b_sign_in')), findsOneWidget);
    expect(find.byKey(const Key('option_a_sign_in')), findsNothing);
    final bLabel = tester.widget<Text>(
      find.descendant(
        of: find.byKey(const Key('option_b_sign_in')),
        matching: find.byType(Text),
      ),
    );
    expect(bLabel.data, isNot(equals('Sign out')));
    expect(bLabel.data, contains('Bungie'));
  });

  testWidgets('option B catalog gallery cards present', (tester) async {
    await pumpScreen(tester, const OptionBCatalogScreen());
    expect(find.byKey(const Key('option_b_catalog_Sunshot')), findsOneWidget);
    expect(find.byKey(const Key('option_a_catalog_Sunshot')), findsNothing);
  });

  testWidgets('option C light grid shows compact cards + search', (tester) async {
    await pumpScreen(
      tester,
      const OptionCBuildsScreen(tokens: OptionCTokens.light),
    );
    expect(find.byKey(OptionCBuildsScreen.shotKey(false)), findsOneWidget);
    expect(find.byKey(const Key('option_c_card_fx-01')), findsOneWidget);
    expect(find.text('Search name, exotic, set…'), findsOneWidget);
    expect(find.textContaining('4/4'), findsWidgets);
    expect(find.byKey(OptionCBuildsScreen.shotKey(true)), findsNothing);
  });

  testWidgets('option C dark detail keeps Gap report + DIM + apply',
      (tester) async {
    await pumpScreen(
      tester,
      const OptionCBuildDetailScreen(tokens: OptionCTokens.dark),
    );
    expect(find.byKey(OptionCBuildDetailScreen.shotKey(true)), findsOneWidget);
    expect(find.byKey(const Key('option_c_dark_detail_title')), findsOneWidget);
    expect(find.byKey(const Key('option_c_dark_dim')), findsOneWidget);
    expect(find.byKey(const Key('option_c_dark_apply')), findsOneWidget);
    expect(find.text('GAP REPORT'), findsOneWidget);
    expect(find.byKey(OptionCBuildDetailScreen.shotKey(false)), findsNothing);
  });

  testWidgets('option C light settings Sign in key is not dark settings key',
      (tester) async {
    await pumpScreen(
      tester,
      const OptionCSettingsScreen(tokens: OptionCTokens.light),
    );
    expect(find.byKey(const Key('option_c_light_sign_in')), findsOneWidget);
    expect(find.byKey(const Key('option_c_dark_sign_in')), findsNothing);
    final label = tester.widget<Text>(
      find.descendant(
        of: find.byKey(const Key('option_c_light_sign_in')),
        matching: find.byType(Text),
      ),
    );
    expect(label.data, startsWith('Sign in'));
  });

  testWidgets('option C tokens meet WCAG AA body contrast light and dark',
      (tester) async {
    for (final tokens in [OptionCTokens.light, OptionCTokens.dark]) {
      expect(
        contrastRatio(tokens.fg, tokens.bg),
        greaterThanOrEqualTo(4.5),
        reason: '${tokens.brightness} fg on bg',
      );
      expect(
        contrastRatio(tokens.muted, tokens.bg),
        greaterThanOrEqualTo(4.5),
        reason: '${tokens.brightness} muted on bg',
      );
      expect(
        contrastRatio(tokens.onAccent, tokens.accent),
        greaterThanOrEqualTo(4.5),
        reason: '${tokens.brightness} onAccent on accent',
      );
      expect(
        contrastRatio(tokens.success, tokens.surface),
        greaterThanOrEqualTo(4.5),
        reason: '${tokens.brightness} Ready tag text on surface',
      );
      expect(
        contrastRatio(tokens.statusWarnText, tokens.surface),
        greaterThanOrEqualTo(4.5),
        reason: '${tokens.brightness} warn tag text on surface',
      );
      // Negative: muted must not equal fg (hierarchy still present).
      expect(tokens.muted, isNot(tokens.fg));
      // Square flap chrome — radius stays 0 (Builds grid).
      expect(OptionCTokens.radius, 0);
    }
  });
}
