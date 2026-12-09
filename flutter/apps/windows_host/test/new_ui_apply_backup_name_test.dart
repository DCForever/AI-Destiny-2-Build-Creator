import 'package:destiny2_windows_host/new_ui/apply/apply_backup_name.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('formatApplyBackupBuildName matches mockup padding rules', () {
    // Mockup: 2026-12-07 1:57 PM Warlock Equipped
    final name = formatApplyBackupBuildName(
      DateTime(2026, 12, 7, 13, 57),
    );
    expect(name, '2026-12-07 1:57 PM Warlock Equipped');
  });

  test('formatApplyBackupBuildName zero-pads month day minutes, not hour', () {
    expect(
      formatApplyBackupBuildName(DateTime(2026, 1, 2, 9, 5)),
      '2026-01-02 9:05 AM Warlock Equipped',
    );
    expect(
      formatApplyBackupBuildName(DateTime(2026, 11, 30, 0, 0)),
      '2026-11-30 12:00 AM Warlock Equipped',
    );
    expect(
      formatApplyBackupBuildName(DateTime(2026, 11, 30, 12, 0)),
      '2026-11-30 12:00 PM Warlock Equipped',
    );
  });
}
