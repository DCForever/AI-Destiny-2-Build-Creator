/// New-UI auto-backup cleanup screen + banner goldens (dark).
@Tags(['ui_polish_golden'])
library;

import 'package:destiny2_db/destiny2_db.dart';
import 'package:destiny2_ui_flutter/destiny2_ui_flutter.dart';
import 'package:destiny2_windows_host/new_ui/builds/new_ui_auto_backup_cleanup_banner.dart';
import 'package:destiny2_windows_host/new_ui/settings/new_ui_auto_backup_cleanup_page.dart';
import 'package:destiny2_windows_host/new_ui/theme/new_ui_tokens.dart';
import 'package:destiny2_windows_host/theme/flap_theme.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:google_fonts/google_fonts.dart';

ThemeData _darkTheme() {
  final base = buildFlapTheme(brightness: Brightness.dark);
  final flap = base.extension<FlapPalette>()!;
  return ThemeData(
    useMaterial3: base.useMaterial3,
    brightness: Brightness.dark,
    colorScheme: base.colorScheme,
    scaffoldBackgroundColor: const Color(NewUiTokens.kPanelDark),
    splashFactory: NoSplash.splashFactory,
    extensions: <ThemeExtension<dynamic>>[flap, NewUiTokens.dark],
    textTheme: base.textTheme,
    primaryTextTheme: base.primaryTextTheme,
  );
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  late AppDatabase db;

  setUp(() async {
    db = AppDatabase.memory();
  });

  tearDown(() async {
    await db.close();
  });

  testWidgets('auto-backup cleanup page dark golden', (tester) async {
    GoogleFonts.config.allowRuntimeFetching = false;
    neonMono(color: const Color(0xFFFFFFFF), fontSize: 12);
    await GoogleFonts.pendingFonts();

    final binding = tester.binding;
    await binding.setSurfaceSize(const Size(1100, 800));
    binding.platformDispatcher.views.first.devicePixelRatio = 1.0;
    addTearDown(() async {
      await binding.setSurfaceSize(null);
    });

    await tester.pumpWidget(
      MaterialApp(
        debugShowCheckedModeBanner: false,
        theme: _darkTheme(),
        home: Scaffold(
          backgroundColor: const Color(NewUiTokens.kPanelDark),
          body: NewUiAutoBackupCleanupPage(
            db: db,
            userId: 1,
            attentionMessage: 'character_backups corrupt JSON: fixture',
            bannerEnabled: true,
            rowsForTest: const [
              AutoBackupCleanupRow(
                buildId: 'auto-backup-u1',
                name: '2026-03-09 12:00 PM Warlock Equipped',
                createdAt: '2026-03-09T12:00:00.000Z',
                untouched: true,
              ),
              AutoBackupCleanupRow(
                buildId: 'auto-backup-e1',
                name: 'Renamed backup',
                createdAt: '2026-03-09T11:00:00.000Z',
                untouched: false,
              ),
            ],
          ),
        ),
      ),
    );
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 50));

    expect(
      find.byKey(const Key('new_ui_auto_backup_cleanup_page')),
      findsOneWidget,
    );
    expect(find.byKey(const Key('new_ui_auto_backup_attention')), findsOneWidget);
    expect(find.textContaining('Auto-backups need attention'), findsOneWidget);
    expect(
      find.byKey(const Key('new_ui_auto_backup_cleanup_row_auto-backup-u1')),
      findsOneWidget,
    );
    // Touched row is present but not selectable.
    final touched = tester.widget<CheckboxListTile>(
      find.byKey(const Key('new_ui_auto_backup_cleanup_row_auto-backup-e1')),
    );
    expect(touched.onChanged, isNull);

    await expectLater(
      find.byType(MaterialApp),
      matchesGoldenFile('goldens/new_ui/auto_backup_cleanup_dark.png'),
    );
  });

  testWidgets('auto-backup cleanup banner dark golden', (tester) async {
    GoogleFonts.config.allowRuntimeFetching = false;
    neonMono(color: const Color(0xFFFFFFFF), fontSize: 12);
    await GoogleFonts.pendingFonts();

    final binding = tester.binding;
    await binding.setSurfaceSize(const Size(1100, 200));
    binding.platformDispatcher.views.first.devicePixelRatio = 1.0;
    addTearDown(() async {
      await binding.setSurfaceSize(null);
    });

    var reviewed = false;
    var dismissed = false;

    await tester.pumpWidget(
      MaterialApp(
        debugShowCheckedModeBanner: false,
        theme: _darkTheme(),
        home: Scaffold(
          backgroundColor: const Color(NewUiTokens.kPanelDark),
          body: NewUiAutoBackupCleanupBanner(
            untouchedCount: 3,
            onReview: () => reviewed = true,
            onNotNow: () => dismissed = true,
          ),
        ),
      ),
    );
    await tester.pump();

    expect(
      find.byKey(const Key('new_ui_auto_backup_cleanup_banner')),
      findsOneWidget,
    );
    expect(find.textContaining('3 untouched auto-backups'), findsOneWidget);

    await tester.tap(find.byKey(const Key('new_ui_auto_backup_banner_review')));
    await tester.pump();
    expect(reviewed, isTrue);

    await tester.tap(find.byKey(const Key('new_ui_auto_backup_banner_not_now')));
    await tester.pump();
    expect(dismissed, isTrue);

    await expectLater(
      find.byType(MaterialApp),
      matchesGoldenFile('goldens/new_ui/auto_backup_cleanup_banner_dark.png'),
    );
  });
}
