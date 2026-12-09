/// New-UI Save as build dialog golden (dark). Synthetic data only.
@Tags(['ui_polish_golden'])
library;

import 'package:destiny2_ui_flutter/destiny2_ui_flutter.dart';
import 'package:destiny2_windows_host/new_ui/detail/new_ui_save_as_build_dialog.dart';
import 'package:destiny2_windows_host/new_ui/theme/new_ui_tokens.dart';
import 'package:destiny2_windows_host/theme/flap_theme.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:google_fonts/google_fonts.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  testWidgets('save as build dialog dark golden', (tester) async {
    GoogleFonts.config.allowRuntimeFetching = false;
    neonMono(color: const Color(0xFFFFFFFF), fontSize: 12);
    await GoogleFonts.pendingFonts();

    final binding = tester.binding;
    await binding.setSurfaceSize(const Size(900, 640));
    binding.platformDispatcher.views.first.devicePixelRatio = 1.0;
    addTearDown(() async {
      await binding.setSurfaceSize(null);
    });

    final base = buildFlapTheme(brightness: Brightness.dark);
    final flap = base.extension<FlapPalette>()!;
    final theme = ThemeData(
      useMaterial3: base.useMaterial3,
      brightness: Brightness.dark,
      colorScheme: base.colorScheme,
      scaffoldBackgroundColor: const Color(NewUiTokens.kPanelDark),
      splashFactory: NoSplash.splashFactory,
      extensions: <ThemeExtension<dynamic>>[flap, NewUiTokens.dark],
      textTheme: base.textTheme,
      primaryTextTheme: base.primaryTextTheme,
    );

    await tester.pumpWidget(
      MaterialApp(
        debugShowCheckedModeBanner: false,
        theme: theme,
        home: const Scaffold(
          backgroundColor: Color(NewUiTokens.kPanelDark),
          body: Center(
            child: SaveAsBuildDialog(
              currentName: '2026-03-09 12:00 PM Warlock Equipped',
            ),
          ),
        ),
      ),
    );
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 50));

    expect(find.byKey(const Key('new_ui_save_as_build_dialog')), findsOneWidget);
    // Title + confirm both say "Save as build" — assert the confirm key.
    expect(find.byKey(const Key('new_ui_save_as_build_confirm')), findsOneWidget);
    expect(
      find.textContaining('Keep this auto-backup as a regular build'),
      findsOneWidget,
    );

    await expectLater(
      find.byType(MaterialApp),
      matchesGoldenFile('goldens/new_ui/save_as_build_dialog_dark.png'),
    );
  });
}
