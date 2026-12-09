/// Follow-up #5: new Catalog layout shows existing _actionMessage failures.
library;

import 'package:destiny2_ui_flutter/destiny2_ui_flutter.dart';
import 'package:destiny2_windows_host/new_ui/catalog/new_ui_catalog_models.dart';
import 'package:destiny2_windows_host/new_ui/catalog/new_ui_catalog_page.dart';
import 'package:destiny2_windows_host/new_ui/theme/new_ui_tokens.dart';
import 'package:destiny2_windows_host/theme/flap_theme.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

Future<void> _pump(
  WidgetTester tester, {
  String? actionMessage,
}) async {
  await tester.binding.setSurfaceSize(const Size(1440, 900));
  addTearDown(() => tester.binding.setSurfaceSize(null));
  final base = buildFlapTheme(brightness: Brightness.dark);
  final flap = base.extension<FlapPalette>()!;
  final query = TextEditingController();
  addTearDown(query.dispose);

  await tester.pumpWidget(
    MaterialApp(
      theme: ThemeData(
        useMaterial3: true,
        brightness: Brightness.dark,
        colorScheme: base.colorScheme,
        extensions: <ThemeExtension<dynamic>>[flap, NewUiTokens.dark],
      ),
      home: Scaffold(
        body: NewUiCatalogPage(
          rows: const [
            NewUiCatalogOwnedRow(
              hash: 1,
              itemName: 'Channeling Cowl (CODA)',
              slot: 'Helmet',
              setName: 'CODA',
              topStat: 'Health +24',
              ownedCount: 1,
            ),
          ],
          collections: const [],
          savedFilterCollectionsEnabled: false,
          queryController: query,
          onQueryChanged: (_) {},
          actionMessage: actionMessage,
        ),
      ),
    ),
  );
  await tester.pump();
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  testWidgets(
    'new Catalog layout shows actionMessage; silent when null (negative)',
    (tester) async {
      await _pump(tester);
      expect(
        find.byKey(const Key('new_ui_catalog_action_message')),
        findsNothing,
      );

      await _pump(
        tester,
        actionMessage: 'Sign in to save filter collections.',
      );
      expect(
        find.byKey(const Key('new_ui_catalog_action_message')),
        findsOneWidget,
      );
      expect(
        find.text('Sign in to save filter collections.'),
        findsOneWidget,
      );

      await _pump(
        tester,
        actionMessage: 'Saved filter not found.',
      );
      expect(find.text('Saved filter not found.'), findsOneWidget);
    },
  );
}
