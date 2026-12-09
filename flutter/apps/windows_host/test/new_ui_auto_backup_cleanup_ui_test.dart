import 'package:destiny2_db/destiny2_db.dart';
import 'package:destiny2_windows_host/new_ui/apply/auto_backup_build.dart';
import 'package:destiny2_windows_host/new_ui/apply/character_backup_build_store.dart';
import 'package:destiny2_windows_host/new_ui/builds/new_ui_auto_backup_cleanup_banner.dart';
import 'package:destiny2_windows_host/new_ui/detail/new_ui_save_as_build_dialog.dart';
import 'package:destiny2_windows_host/new_ui/settings/new_ui_auto_backup_cleanup_page.dart';
import 'package:destiny2_windows_host/new_ui/theme/new_ui_tokens.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

Widget _darkHarness(Widget child) {
  return MaterialApp(
    theme: ThemeData.dark().copyWith(
      extensions: <ThemeExtension<dynamic>>[NewUiTokens.dark],
    ),
    home: Scaffold(body: child),
  );
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  late AppDatabase db;

  setUp(() {
    db = AppDatabase.memory();
  });

  tearDown(() async {
    await db.close();
  });

  testWidgets('cleanup screen marks untouched and blocks edited selection (dark)',
      (tester) async {
    final userId = await insertUser(
      db,
      bungieMembershipId: 'm-ui',
      membershipType: 3,
    );
    const now = '2026-03-09T12:00:00.000Z';
    await insertAutoBackupBuild(
      db,
      userId,
      const AutoBackupInsert(
        backupId: 'ok',
        name: '2026-03-09 12:00 PM Warlock Equipped',
        createdAt: now,
        wornLoadoutJson: '{}',
      ),
      now: now,
    );
    await insertAutoBackupBuild(
      db,
      userId,
      const AutoBackupInsert(
        backupId: 'ed',
        name: '2026-03-09 12:01 PM Warlock Equipped',
        createdAt: now,
        wornLoadoutJson: '{}',
      ),
      now: now,
    );
    await updateBuildRecord(
      db,
      userId,
      autoBackupBuildId('ed'),
      name: 'Edited name',
      now: '2026-03-09T13:00:00.000Z',
    );

    await tester.pumpWidget(
      _darkHarness(
        NewUiAutoBackupCleanupPage(db: db, userId: userId),
      ),
    );
    await tester.pumpAndSettle();

    expect(
      find.byKey(const Key('new_ui_auto_backup_cleanup_page')),
      findsOneWidget,
    );
    expect(
      find.byKey(Key('new_ui_auto_backup_cleanup_row_${autoBackupBuildId('ok')}')),
      findsOneWidget,
    );
    final edited = tester.widget<CheckboxListTile>(
      find.byKey(
        Key('new_ui_auto_backup_cleanup_row_${autoBackupBuildId('ed')}'),
      ),
    );
    expect(edited.onChanged, isNull);

    await tester.tap(
      find.byKey(
        Key('new_ui_auto_backup_cleanup_row_${autoBackupBuildId('ok')}'),
      ),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('new_ui_auto_backup_cleanup_delete')));
    await tester.pumpAndSettle();
    expect(
      find.byKey(const Key('new_ui_auto_backup_cleanup_confirm')),
      findsOneWidget,
    );
    await tester.tap(
      find.byKey(const Key('new_ui_auto_backup_cleanup_confirm_delete')),
    );
    await tester.pumpAndSettle();

    expect(await getBuild(db, userId, autoBackupBuildId('ok')), isNull);
    expect(await getBuild(db, userId, autoBackupBuildId('ed')), isNotNull);
  });

  testWidgets('cleanup banner Review / Not now (dark)', (tester) async {
    var reviewed = false;
    var dismissed = false;
    await tester.pumpWidget(
      _darkHarness(
        NewUiAutoBackupCleanupBanner(
          untouchedCount: 2,
          onReview: () => reviewed = true,
          onNotNow: () => dismissed = true,
        ),
      ),
    );
    expect(
      find.byKey(const Key('new_ui_auto_backup_cleanup_banner')),
      findsOneWidget,
    );
    await tester.tap(
      find.byKey(const Key('new_ui_auto_backup_banner_review')),
    );
    await tester.pump();
    expect(reviewed, isTrue);
    await tester.tap(
      find.byKey(const Key('new_ui_auto_backup_banner_not_now')),
    );
    await tester.pump();
    expect(dismissed, isTrue);
  });

  testWidgets('promote then re-pump lists build without Auto-backup badge',
      (tester) async {
    final userId = await ensureAutoBackupUserId(db);
    const now = '2026-03-09T12:00:00.000Z';
    await insertAutoBackupBuild(
      db,
      userId,
      const AutoBackupInsert(
        backupId: 'prom',
        name: '2026-03-09 12:00 PM Warlock Equipped',
        createdAt: now,
        wornLoadoutJson: '{}',
      ),
      now: now,
    );
    final buildId = autoBackupBuildId('prom');
    await promoteAutoBackupToUserBuild(
      db,
      userId,
      buildId,
      newName: 'Official After Restart',
      now: '2026-03-09T13:00:00.000Z',
    );

    // Simulate restart: fresh projection from DB.
    final listed = await listBuilds(db, userId);
    final projected = [
      for (final b in listed) mockBuildFromLibraryBuildRecord(b),
    ];
    expect(projected, hasLength(1));
    expect(projected.single.id, buildId);
    expect(projected.single.name, 'Official After Restart');
    expect(isAutoBackupBuild(projected.single), isFalse);
    expect(projected.single.loop, isNot(kAutoBackupSourceLine));
  });

  testWidgets('Save as build dialog returns optional rename (dark)',
      (tester) async {
    SaveAsBuildDialogResult? result;
    await tester.pumpWidget(
      _darkHarness(
        Builder(
          builder: (context) => FilledButton(
            key: const Key('open_save_as'),
            onPressed: () async {
              result = await showSaveAsBuildDialog(
                context: context,
                currentName: '2026-03-09 12:00 PM Warlock Equipped',
              );
            },
            child: const Text('Open'),
          ),
        ),
      ),
    );
    await tester.tap(find.byKey(const Key('open_save_as')));
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('new_ui_save_as_build_dialog')), findsOneWidget);
    await tester.enterText(
      find.byKey(const Key('new_ui_save_as_build_name_field')),
      'My Official',
    );
    await tester.tap(find.byKey(const Key('new_ui_save_as_build_confirm')));
    await tester.pumpAndSettle();
    expect(result?.newName, 'My Official');
  });
}
