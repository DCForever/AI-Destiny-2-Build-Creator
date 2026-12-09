import 'package:flutter/material.dart';

import '../theme/new_ui_button_style.dart';
import '../theme/new_ui_tokens.dart';

/// Weekly prompt to review untouched auto-backed-up builds.
class NewUiAutoBackupCleanupBanner extends StatelessWidget {
  const NewUiAutoBackupCleanupBanner({
    super.key,
    required this.onReview,
    required this.onNotNow,
    this.untouchedCount = 0,
  });

  final VoidCallback onReview;
  final VoidCallback onNotNow;
  final int untouchedCount;

  @override
  Widget build(BuildContext context) {
    final tokens = NewUiTokens.of(context);
    final countLabel = untouchedCount < 1
        ? 'untouched auto-backups'
        : untouchedCount == 1
            ? '1 untouched auto-backup'
            : '$untouchedCount untouched auto-backups';
    return Material(
      key: const Key('new_ui_auto_backup_cleanup_banner'),
      color: tokens.panelRaised,
      child: DecoratedBox(
        decoration: BoxDecoration(
          border: Border(
            bottom: BorderSide(color: tokens.hairlineStrong),
          ),
        ),
        child: Padding(
          padding: const EdgeInsets.symmetric(
            horizontal: NewUiTokens.spaceMd,
            vertical: NewUiTokens.spaceSm,
          ),
          child: Row(
            children: [
              Expanded(
                child: Text(
                  'You have $countLabel. Review and clean up when ready.',
                  style: TextStyle(
                    color: tokens.foreground,
                    fontSize: 12.5,
                    height: 1.3,
                  ),
                ),
              ),
              TextButton(
                key: const Key('new_ui_auto_backup_banner_not_now'),
                onPressed: onNotNow,
                style: TextButton.styleFrom(
                  foregroundColor: tokens.muted,
                  visualDensity: VisualDensity.compact,
                ),
                child: Text(
                  'Not now',
                  style: newUiButtonLabelStyle(context, color: tokens.muted),
                ),
              ),
              const SizedBox(width: NewUiTokens.spaceXs),
              FilledButton(
                key: const Key('new_ui_auto_backup_banner_review'),
                onPressed: onReview,
                style: FilledButton.styleFrom(
                  backgroundColor: tokens.signal,
                  foregroundColor: tokens.panel,
                  visualDensity: VisualDensity.compact,
                  padding:
                      const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                  minimumSize: const Size(0, 28),
                  shape: const RoundedRectangleBorder(
                    borderRadius: BorderRadius.all(Radius.circular(2)),
                  ),
                ),
                child: Text(
                  'Review',
                  style: newUiButtonLabelStyle(context, color: tokens.panel),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
