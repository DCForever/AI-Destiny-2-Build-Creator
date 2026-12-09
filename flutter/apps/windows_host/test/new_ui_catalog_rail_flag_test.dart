/// End-validation #5: DBD-41 kill switch hides/shows saved collections rail.
library;

import 'package:destiny2_windows_host/new_ui/catalog/new_ui_catalog_models.dart';
import 'package:destiny2_windows_host/new_ui/catalog/new_ui_catalog_page.dart';
import 'package:destiny2_windows_host/new_ui/theme/new_ui_tokens.dart';
import 'package:destiny2_windows_host/theme/flap_theme.dart';
import 'package:destiny2_ui_flutter/destiny2_ui_flutter.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

Future<void> _pump(
  WidgetTester tester, {
  required bool collectionsEnabled,
}) async {
  await tester.binding.setSurfaceSize(const Size(1440, 900));
  addTearDown(() => tester.binding.setSurfaceSize(null));
  final base = buildFlapTheme(brightness: Brightness.dark);
  final flap = base.extension<FlapPalette>()!;
  final theme = ThemeData(
    useMaterial3: true,
    brightness: Brightness.dark,
    colorScheme: base.colorScheme,
    extensions: <ThemeExtension<dynamic>>[flap, NewUiTokens.dark],
  );
  final query = TextEditingController();
  addTearDown(query.dispose);

  await tester.pumpWidget(
    MaterialApp(
      theme: theme,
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
          collections: const [
            NewUiCatalogCollectionRow(
              id: 'c1',
              name: 'CODA kit',
              summary: 'Include: CODA',
              matchCount: 1,
            ),
          ],
          savedFilterCollectionsEnabled: collectionsEnabled,
          queryController: query,
          onQueryChanged: (_) {},
        ),
      ),
    ),
  );
  await tester.pump();
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  testWidgets(
    'new_ui catalog rail absent when DBD-41 off; present when on (negative)',
    (tester) async {
      await _pump(tester, collectionsEnabled: false);
      expect(find.byKey(const Key('new_ui_catalog_rail')), findsNothing);
      expect(find.byKey(const Key('new_ui_catalog_page')), findsOneWidget);
      expect(find.byKey(const Key('new_ui_catalog_table')), findsOneWidget);
      // Negative: table must still render when the rail is hidden.
      expect(
        tester.widgetList(find.text('Channeling Cowl (CODA)')).length,
        greaterThanOrEqualTo(1),
      );

      await _pump(tester, collectionsEnabled: true);
      expect(find.byKey(const Key('new_ui_catalog_rail')), findsOneWidget);
      expect(
        find.byKey(const Key('new_ui_catalog_collection_c1')),
        findsOneWidget,
      );
      // Negative: rail must not claim to mutate inventory copy.
      expect(
        find.textContaining('never changes your inventory'),
        findsOneWidget,
      );
    },
  );
}
