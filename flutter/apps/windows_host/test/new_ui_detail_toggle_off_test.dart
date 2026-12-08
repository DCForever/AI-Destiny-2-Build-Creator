import 'package:destiny2_windows_host/builds_mock/builds_mock_controller.dart';
import 'package:destiny2_windows_host/builds_mock/builds_mock_page.dart';
import 'package:destiny2_windows_host/theme/flap_theme.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

/// Toggle OFF must keep legacy detail (no new_ui detail keys).
void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  testWidgets('newUiEnabled false keeps legacy detail; new_ui detail absent',
      (tester) async {
    await tester.binding.setSurfaceSize(const Size(1440, 900));
    addTearDown(() => tester.binding.setSurfaceSize(null));

    final controller = BuildsMockController();
    final firstId = controller.fixture.builds.first.id;
    controller.openBuildDetail(firstId);

    await tester.pumpWidget(
      MaterialApp(
        theme: buildFlapTheme(brightness: Brightness.dark),
        home: Scaffold(
          body: BuildsMockPage(
            controller: controller,
            newUiEnabled: false,
          ),
        ),
      ),
    );
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 50));

    expect(find.byKey(const Key('builds_mock_build_detail')), findsOneWidget);
    expect(find.byKey(const Key('builds_mock_detail_back')), findsOneWidget);
    // Negative: new-UI detail surfaces must not mount when toggle is OFF.
    expect(find.byKey(Key('new_ui_build_detail_$firstId')), findsNothing);
    expect(find.byKey(const Key('new_ui_detail_tabs')), findsNothing);
    expect(find.byKey(const Key('new_ui_detail_overview')), findsNothing);
  });
}
