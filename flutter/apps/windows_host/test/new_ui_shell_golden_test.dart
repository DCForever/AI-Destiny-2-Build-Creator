/// New-UI shell rail golden (preview). Allowed under goldens/new_ui/ without
/// `golden-change` (new file only).
@Tags(['ui_polish_golden'])
library;

import 'package:destiny2_windows_host/new_ui/shell/new_ui_shell.dart';
import 'package:destiny2_windows_host/new_ui/theme/new_ui_tokens.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  testWidgets('new_ui shell rail desktop golden', (tester) async {
    final binding = tester.binding;
    await binding.setSurfaceSize(const Size(1280, 800));
    binding.platformDispatcher.views.first.devicePixelRatio = 1.0;
    addTearDown(() async {
      await binding.setSurfaceSize(null);
    });

    await tester.pumpWidget(
      MaterialApp(
        debugShowCheckedModeBanner: false,
        theme: ThemeData(
          brightness: Brightness.dark,
          extensions: const <ThemeExtension<dynamic>>[NewUiTokens.dark],
        ),
        home: Scaffold(
          body: NewUiShell(
            selectedIndex: 2,
            onDestinationSelected: (_) {},
            child: const ColoredBox(
              color: Color(0xFF1A222C),
              child: Center(child: Text('Builds body (legacy until later PR)')),
            ),
          ),
        ),
      ),
    );
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 50));

    await expectLater(
      find.byType(MaterialApp),
      matchesGoldenFile('goldens/new_ui/shell_rail_desktop.png'),
    );
  });
}
