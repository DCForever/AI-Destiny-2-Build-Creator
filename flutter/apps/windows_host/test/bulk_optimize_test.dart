/// BUG-20261218-023 regression: there is no bulk Optimize (Bulk Fill In exists).
///
/// Daniel, Dec 19, 2026 2:25 PM ET: "All builds". Bulk Optimize runs on all
/// builds, not only the builds the current search or filters show.
library;

import 'package:destiny2_windows_host/builds_mock/builds_mock_controller.dart';
import 'package:destiny2_windows_host/builds_mock/builds_mock_fixture.dart';
import 'package:destiny2_windows_host/builds_mock/builds_mock_page.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'test_material_theme.dart';

Future<BuildsMockController> _pumpBuilds(WidgetTester tester) async {
  final controller = BuildsMockController(
    fixture: loadBuildsMockFixture(),
    showMockBanner: false,
  );
  addTearDown(controller.dispose);
  await tester.binding.setSurfaceSize(const Size(1400, 1000));
  addTearDown(() => tester.binding.setSurfaceSize(null));
  await tester.pumpWidget(MaterialApp(
    theme: testMaterialTheme(),
    home: BuildsMockPage(controller: controller, bulkFillInEnabled: true),
  ));
  await tester.pump();
  return controller;
}

void main() {
  testWidgets('a bulk Optimize entry point exists next to Bulk Fill In',
      (tester) async {
    await _pumpBuilds(tester);

    // Setup: Bulk Fill In entry is present when its setting is on.
    expect(find.byKey(const Key('builds_mock_bulk_fill_in')), findsOneWidget,
        reason: 'setup: Bulk Fill In visible');

    expect(
      find.byKey(const Key('builds_mock_bulk_optimize')),
      findsOneWidget,
      reason: 'BUG-023: no bulk Optimize entry point on the Builds screen',
    );
  });

  testWidgets('bulk Optimize lists every build, even when a filter hides some',
      (tester) async {
    final controller = await _pumpBuilds(tester);
    final allIds = [for (final b in controller.fixture.builds) b.id];
    expect(allIds.length, greaterThan(1), reason: 'setup: fixture has builds');

    // Filter to one subclass so the visible list is smaller than all builds.
    controller.setFilterSubclass('Strand');
    await tester.pump();
    expect(
      controller.visibleBuilds.length,
      lessThan(allIds.length),
      reason: 'setup: the Strand filter hides some builds',
    );

    final entry = find.byKey(const Key('builds_mock_bulk_optimize'));
    expect(
      entry,
      findsOneWidget,
      reason: 'BUG-023: no bulk Optimize entry point on the Builds screen',
    );
    await tester.tap(entry);
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 300));

    expect(
      find.byKey(const Key('bulk_optimize_dialog')),
      findsOneWidget,
      reason: 'BUG-023: bulk Optimize opens its dry-run list',
    );
    for (final id in allIds) {
      expect(
        find.byKey(Key('bulk_optimize_row_$id')),
        findsOneWidget,
        reason:
            'BUG-023: bulk Optimize runs on all builds, so build $id must be listed even when filtered out',
      );
    }
  });
}
