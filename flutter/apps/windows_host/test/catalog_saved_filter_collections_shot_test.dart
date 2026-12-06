// Capture PNG for DBD-41 Saved filter collections chrome.
//
// Writes under Directory.systemTemp (or DBD41_SHOT_DIR). Copy to the agent
// artifacts folder outside this file — tests must not hardcode
// /opt/cursor/artifacts (skeptic path guard).
//
// ```text
// flutter test test/catalog_saved_filter_collections_shot_test.dart
// ```

import 'dart:io';
import 'dart:ui' as ui;

import 'package:destiny2_ui_flutter/destiny2_ui_flutter.dart';
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  testWidgets('render Saved filter collections → artifact PNG', (tester) async {
    final outDir = Directory(
      Platform.environment['DBD41_SHOT_DIR'] ??
          Directory.systemTemp.createTempSync('dbd41-shot-').path,
    );
    if (!outDir.existsSync()) {
      outDir.createSync(recursive: true);
    }
    final artifactPath = '${outDir.path}/dbd-41-saved-filters.png';

    await tester.binding.setSurfaceSize(const Size(320, 120));
    addTearDown(() => tester.binding.setSurfaceSize(null));

    await tester.pumpWidget(
      MaterialApp(
        theme: buildFlapThemeBase(brightness: Brightness.dark),
        home: Scaffold(
          backgroundColor: const Color(0xFF0B1220),
          body: RepaintBoundary(
            key: const Key('dbd41_shot_boundary'),
            child: Align(
              alignment: Alignment.topLeft,
              child: Padding(
                padding: const EdgeInsets.all(16),
                child: CatalogFilterCollectionsControl(
                  items: const [
                    CatalogFilterCollectionItem(
                      id: 'wc-1',
                      name: 'Void Kinetic',
                      summary: 'element:Void · slot:Kinetic',
                    ),
                    CatalogFilterCollectionItem(
                      id: 'wc-2',
                      name: 'Solar Specials',
                      summary: 'element:Solar · ammo:Special',
                    ),
                  ],
                  browseModeLabel: 'weapons',
                  canSave: true,
                  signedIn: true,
                ),
              ),
            ),
          ),
        ),
      ),
    );

    await tester.pump();
    await tester.pump(const Duration(milliseconds: 100));

    expect(
      find.byKey(const Key('catalog_filter_collections_saved')),
      findsOneWidget,
    );
    // Negative: leave Overlay closed — open+toImage hangs in this binding.
    expect(
      find.byKey(const Key('catalog_filter_collections_menu')),
      findsNothing,
    );

    final boundary = tester.renderObject<RenderRepaintBoundary>(
      find.byKey(const Key('dbd41_shot_boundary')),
    );
    await tester.runAsync(() async {
      final image = await boundary.toImage(pixelRatio: 2.0);
      final bytes = await image.toByteData(format: ui.ImageByteFormat.png);
      expect(bytes!.lengthInBytes, greaterThan(800));
      final file = File(artifactPath);
      file.writeAsBytesSync(bytes.buffer.asUint8List());
      expect(file.lengthSync(), greaterThan(800));
      expect(
        file.uri.pathSegments.last,
        'dbd-41-saved-filters.png',
      );
    });
  });
}
