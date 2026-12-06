// Capture PNG for DBD-41 Saved filter collections chrome.
//
// Real CatalogFilterCollectionsControl render. Opening the Overlay menu then
// calling toImage hangs under TestWidgetsFlutterBinding (google_fonts pending
// loads); this capture keeps the menu closed. Readable Inter glyphs may be
// missing when fonts.gstatic is blocked — icons still prove the real widget.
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
    const artifactPath = '/opt/cursor/artifacts/dbd-41-saved-filters.png';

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
      expect(bytes, isNotNull);
      final file = File(artifactPath)..parent.createSync(recursive: true);
      file.writeAsBytesSync(bytes!.buffer.asUint8List());
      expect(file.lengthSync(), greaterThan(800));
    });
  });
}
