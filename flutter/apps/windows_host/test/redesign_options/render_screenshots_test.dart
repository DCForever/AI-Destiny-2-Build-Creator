import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'fonts.dart';
import 'option_a.dart';
import 'option_b.dart';
import 'option_c.dart';
import 'option_c_tokens.dart';

/// Renders 1280×800 mockup PNGs with Roboto (SDK FontLoader).
///
/// Goldens live under repo `docs/ui-polish/redesign/` for Daniel's review.
/// Regenerate:
/// ```bash
/// cd flutter/apps/windows_host
/// flutter test test/redesign_options/render_screenshots_test.dart --update-goldens
/// ```
void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUpAll(loadRedesignMockupFonts);

  setUp(() {
    final previous = debugDisableShadows;
    debugDisableShadows = true;
    addTearDown(() => debugDisableShadows = previous);
  });

  Future<void> pumpAndGolden(
    WidgetTester tester, {
    required Widget screen,
    required Key rootKey,
    required String relativeGolden,
  }) async {
    const size = Size(1280, 800);
    final view = tester.view;
    view.physicalSize = size;
    view.devicePixelRatio = 1.0;
    addTearDown(view.resetPhysicalSize);
    addTearDown(view.resetDevicePixelRatio);
    await tester.binding.setSurfaceSize(size);
    addTearDown(() => tester.binding.setSurfaceSize(null));

    await tester.pumpWidget(
      MediaQuery(
        data: const MediaQueryData(size: size, devicePixelRatio: 1),
        child: MaterialApp(
          debugShowCheckedModeBanner: false,
          home: screen,
        ),
      ),
    );
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 50));
    await tester.pump(const Duration(milliseconds: 50));

    expect(find.byKey(rootKey), findsOneWidget);
    // Negative: docs path must stay outside lib/ (string check on golden path).
    expect(relativeGolden.contains('/lib/'), isFalse);

    await expectLater(
      find.byKey(rootKey),
      matchesGoldenFile(relativeGolden),
    );

    // Flutter resolves golden paths relative to this test file's directory.
    final resolved = File.fromUri(
      Uri.file('${Directory.current.path}/test/redesign_options/')
          .resolve(relativeGolden),
    );
    expect(
      resolved.existsSync(),
      isTrue,
      reason: 'missing golden at ${resolved.path}',
    );
    expect(resolved.lengthSync(), greaterThan(20 * 1024));
  }

  group('option A', () {
    testWidgets('builds', (tester) async {
      await pumpAndGolden(
        tester,
        screen: const OptionABuildsScreen(),
        rootKey: OptionABuildsScreen.shotKey,
        relativeGolden:
            '../../../../../docs/ui-polish/redesign/option-a/builds.png',
      );
    });

    testWidgets('catalog', (tester) async {
      await pumpAndGolden(
        tester,
        screen: const OptionACatalogScreen(),
        rootKey: OptionACatalogScreen.shotKey,
        relativeGolden:
            '../../../../../docs/ui-polish/redesign/option-a/catalog.png',
      );
    });

    testWidgets('settings', (tester) async {
      await pumpAndGolden(
        tester,
        screen: const OptionASettingsScreen(),
        rootKey: OptionASettingsScreen.shotKey,
        relativeGolden:
            '../../../../../docs/ui-polish/redesign/option-a/settings.png',
      );
    });
  });

  group('option B', () {
    testWidgets('builds', (tester) async {
      await pumpAndGolden(
        tester,
        screen: const OptionBBuildsScreen(),
        rootKey: OptionBBuildsScreen.shotKey,
        relativeGolden:
            '../../../../../docs/ui-polish/redesign/option-b/builds.png',
      );
    });

    testWidgets('build detail', (tester) async {
      await pumpAndGolden(
        tester,
        screen: const OptionBBuildDetailScreen(),
        rootKey: OptionBBuildDetailScreen.shotKey,
        relativeGolden:
            '../../../../../docs/ui-polish/redesign/option-b/build-detail.png',
      );
    });

    testWidgets('catalog', (tester) async {
      await pumpAndGolden(
        tester,
        screen: const OptionBCatalogScreen(),
        rootKey: OptionBCatalogScreen.shotKey,
        relativeGolden:
            '../../../../../docs/ui-polish/redesign/option-b/catalog.png',
      );
    });

    testWidgets('settings', (tester) async {
      await pumpAndGolden(
        tester,
        screen: const OptionBSettingsScreen(),
        rootKey: OptionBSettingsScreen.shotKey,
        relativeGolden:
            '../../../../../docs/ui-polish/redesign/option-b/settings.png',
      );
    });
  });

  group('option C light', () {
    testWidgets('builds', (tester) async {
      await pumpAndGolden(
        tester,
        screen: const OptionCBuildsScreen(tokens: OptionCTokens.light),
        rootKey: OptionCBuildsScreen.shotKey(false),
        relativeGolden:
            '../../../../../docs/ui-polish/redesign/option-c/light/builds.png',
      );
    });

    testWidgets('build detail', (tester) async {
      await pumpAndGolden(
        tester,
        screen: const OptionCBuildDetailScreen(tokens: OptionCTokens.light),
        rootKey: OptionCBuildDetailScreen.shotKey(false),
        relativeGolden:
            '../../../../../docs/ui-polish/redesign/option-c/light/build-detail.png',
      );
    });

    testWidgets('catalog', (tester) async {
      await pumpAndGolden(
        tester,
        screen: const OptionCCatalogScreen(tokens: OptionCTokens.light),
        rootKey: OptionCCatalogScreen.shotKey(false),
        relativeGolden:
            '../../../../../docs/ui-polish/redesign/option-c/light/catalog.png',
      );
    });

    testWidgets('settings', (tester) async {
      await pumpAndGolden(
        tester,
        screen: const OptionCSettingsScreen(tokens: OptionCTokens.light),
        rootKey: OptionCSettingsScreen.shotKey(false),
        relativeGolden:
            '../../../../../docs/ui-polish/redesign/option-c/light/settings.png',
      );
    });
  });

  group('option C dark', () {
    testWidgets('builds', (tester) async {
      await pumpAndGolden(
        tester,
        screen: const OptionCBuildsScreen(tokens: OptionCTokens.dark),
        rootKey: OptionCBuildsScreen.shotKey(true),
        relativeGolden:
            '../../../../../docs/ui-polish/redesign/option-c/dark/builds.png',
      );
    });

    testWidgets('build detail', (tester) async {
      await pumpAndGolden(
        tester,
        screen: const OptionCBuildDetailScreen(tokens: OptionCTokens.dark),
        rootKey: OptionCBuildDetailScreen.shotKey(true),
        relativeGolden:
            '../../../../../docs/ui-polish/redesign/option-c/dark/build-detail.png',
      );
    });

    testWidgets('catalog', (tester) async {
      await pumpAndGolden(
        tester,
        screen: const OptionCCatalogScreen(tokens: OptionCTokens.dark),
        rootKey: OptionCCatalogScreen.shotKey(true),
        relativeGolden:
            '../../../../../docs/ui-polish/redesign/option-c/dark/catalog.png',
      );
    });

    testWidgets('settings', (tester) async {
      await pumpAndGolden(
        tester,
        screen: const OptionCSettingsScreen(tokens: OptionCTokens.dark),
        rootKey: OptionCSettingsScreen.shotKey(true),
        relativeGolden:
            '../../../../../docs/ui-polish/redesign/option-c/dark/settings.png',
      );
    });
  });
}
