import 'package:destiny2_windows_host/new_ui/shell/new_ui_shell.dart';
import 'package:destiny2_windows_host/new_ui/theme/new_ui_tokens.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  testWidgets('NewUiShell paints cyan signal rail and keeps page child',
      (tester) async {
    var selected = 2;
    await tester.pumpWidget(
      MaterialApp(
        theme: ThemeData(
          brightness: Brightness.dark,
          extensions: const <ThemeExtension<dynamic>>[NewUiTokens.dark],
        ),
        home: Scaffold(
          body: NewUiShell(
            selectedIndex: selected,
            onDestinationSelected: (i) => selected = i,
            child: const Text('page-body', key: Key('page_body')),
          ),
        ),
      ),
    );

    expect(find.byKey(const Key('new_ui_nav_rail')), findsOneWidget);
    expect(find.byKey(const Key('page_body')), findsOneWidget);
    expect(find.text('Builds'), findsOneWidget);

    final tokens = NewUiTokens.dark;
    expect(tokens.signal.toARGB32(), NewUiTokens.kSignalDark);
    expect(tokens.signal.toARGB32(), isNot(equals(0xFFE0E0E0)));
    expect(find.byKey(const Key('host_nav_rail')), findsNothing);
  });

  test('tier 100+ hatch uses gold tokens distinct from signal cyan', () {
    const tokens = NewUiTokens.dark;
    expect(tokens.tier100Plus.toARGB32(), NewUiTokens.kTier100Plus);
    expect(tokens.tier100Plus.toARGB32(), isNot(equals(tokens.signal.toARGB32())));
    expect(tokens.tier100PlusHatch.toARGB32(), NewUiTokens.kTier100PlusHatch);
  });
}
