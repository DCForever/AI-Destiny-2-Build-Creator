import 'package:destiny2_windows_host/new_ui/apply/apply_backup_prompt_dialog.dart';
import 'package:destiny2_windows_host/new_ui/theme/new_ui_tokens.dart';
import 'package:destiny2_windows_host/theme/flap_theme.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

Widget _wrap(Widget child) {
  return MaterialApp(
    theme: buildFlapTheme(
      brightness: Brightness.dark,
    ).copyWith(extensions: const [NewUiTokens.dark]),
    home: Scaffold(body: child),
  );
}

void _expectCancelResult(ApplyBackupPromptResult? result) {
  expect(result, ApplyBackupPromptResult.cancel);
}

void main() {
  testWidgets('prompt shows generated name once with required copy',
      (tester) async {
    ApplyBackupPromptResult? result;
    await tester.pumpWidget(
      _wrap(
        Builder(
          builder: (context) {
            return FilledButton(
              key: const Key('open'),
              onPressed: () async {
                result = await showApplyBackupPromptDialog(
                  context: context,
                  applyBuildName: 'Dawn Chorus + Ergo Sum',
                  generatedBackupName: '2026-12-07 1:57 PM Warlock Equipped',
                );
              },
              child: const Text('open'),
            );
          },
        ),
      ),
    );
    await tester.tap(find.byKey(const Key('open')));
    await tester.pumpAndSettle();

    expect(find.byKey(const Key('new_ui_apply_backup_prompt')), findsOneWidget);
    expect(find.text(kApplyBackupPromptTitle), findsOneWidget);
    expect(
      find.textContaining('Dawn Chorus + Ergo Sum'),
      findsOneWidget,
    );
    expect(
      find.text('2026-12-07 1:57 PM Warlock Equipped'),
      findsOneWidget,
    );
    expect(find.text(kApplyBackupPromptHint), findsOneWidget);
    expect(find.text(kApplyBackupPromptEscHint), findsOneWidget);
    expect(find.text(kApplyBackupPromptCancel), findsOneWidget);
    expect(find.text(kApplyBackupPromptWithout), findsOneWidget);
    expect(find.text(kApplyBackupPromptPrimary), findsOneWidget);
    // Name is shown, not edited — no editable TextField.
    expect(find.byType(TextField), findsNothing);

    await tester.tap(find.byKey(const Key('new_ui_apply_backup_prompt_cancel')));
    await tester.pumpAndSettle();
    _expectCancelResult(result);
    // Prompt appears at most once per open.
    expect(find.byKey(const Key('new_ui_apply_backup_prompt')), findsNothing);
  });

  testWidgets('Esc cancels without applying', (tester) async {
    ApplyBackupPromptResult? result;
    await tester.pumpWidget(
      _wrap(
        Builder(
          builder: (context) {
            return FilledButton(
              onPressed: () async {
                result = await showApplyBackupPromptDialog(
                  context: context,
                  applyBuildName: 'Build',
                  generatedBackupName: '2026-12-07 1:57 PM Warlock Equipped',
                );
              },
              child: const Text('open'),
            );
          },
        ),
      ),
    );
    await tester.tap(find.text('open'));
    await tester.pumpAndSettle();
    await tester.sendKeyEvent(LogicalKeyboardKey.escape);
    await tester.pumpAndSettle();
    _expectCancelResult(result);
  });

  testWidgets('Back up and apply / Apply without backup return choices',
      (tester) async {
    ApplyBackupPromptResult? primary;
    await tester.pumpWidget(
      _wrap(
        Builder(
          builder: (context) {
            return FilledButton(
              onPressed: () async {
                primary = await showApplyBackupPromptDialog(
                  context: context,
                  applyBuildName: 'Build',
                  generatedBackupName: 'name',
                );
              },
              child: const Text('open'),
            );
          },
        ),
      ),
    );
    await tester.tap(find.text('open'));
    await tester.pumpAndSettle();
    await tester.tap(
      find.byKey(const Key('new_ui_apply_backup_prompt_primary')),
    );
    await tester.pumpAndSettle();
    expect(primary, ApplyBackupPromptResult.backupAndApply);

    ApplyBackupPromptResult? without;
    await tester.pumpWidget(
      _wrap(
        Builder(
          builder: (context) {
            return FilledButton(
              onPressed: () async {
                without = await showApplyBackupPromptDialog(
                  context: context,
                  applyBuildName: 'Build',
                  generatedBackupName: 'name',
                );
              },
              child: const Text('open'),
            );
          },
        ),
      ),
    );
    await tester.tap(find.text('open'));
    await tester.pumpAndSettle();
    await tester.tap(
      find.byKey(const Key('new_ui_apply_backup_prompt_without')),
    );
    await tester.pumpAndSettle();
    expect(without, ApplyBackupPromptResult.applyWithoutBackup);
  });
}
