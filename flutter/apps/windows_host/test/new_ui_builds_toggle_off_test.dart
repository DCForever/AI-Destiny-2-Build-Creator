import 'package:destiny2_windows_host/builds_mock/builds_mock_controller.dart';
import 'package:destiny2_windows_host/builds_mock/builds_mock_page.dart';
import 'package:destiny2_windows_host/theme/flap_theme.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

/// Toggle OFF must keep the legacy browse path (no new_ui widgets).
void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  testWidgets('newUiEnabled false keeps legacy cards; new_ui keys absent',
      (tester) async {
    await tester.binding.setSurfaceSize(const Size(1440, 900));
    addTearDown(() => tester.binding.setSurfaceSize(null));

    await tester.pumpWidget(
      MaterialApp(
        theme: buildFlapTheme(brightness: Brightness.dark),
        home: Scaffold(
          body: BuildsMockPage(
            controller: BuildsMockController(),
            newUiEnabled: false,
          ),
        ),
      ),
    );
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 50));

    expect(find.byKey(const Key('builds_mock_detail')), findsOneWidget);
    expect(find.byKey(const Key('builds_mock_card_layout')), findsOneWidget);
    // Negative: new-UI surfaces must not mount when toggle is OFF.
    expect(find.byKey(const Key('new_ui_builds_browse')), findsNothing);
    expect(find.byKey(const Key('new_ui_builds_rail')), findsNothing);
    expect(find.byKey(const Key('new_ui_subclass_filter_row')), findsNothing);
  });
}
