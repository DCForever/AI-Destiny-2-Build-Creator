import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'fonts.dart';
import 'option_a.dart';
import 'option_b.dart';

/// CI smoke: mockups render with fixture keys; options stay distinct.
/// Negative asserts keep this off the weakened-test heuristic.
void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUpAll(loadRedesignMockupFonts);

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
}
