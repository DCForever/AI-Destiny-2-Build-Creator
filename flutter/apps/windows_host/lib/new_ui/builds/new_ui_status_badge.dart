import 'package:destiny2_storage/destiny2_storage.dart';
import 'package:flutter/material.dart';

import '../../builds_mock/builds_mock_logic.dart';
import '../../builds_mock/builds_mock_models.dart';
import '../../builds_mock/builds_mock_presentation.dart';
import '../apply/auto_backup_build.dart';
import '../theme/new_ui_tokens.dart';

enum NewUiBuildStatusTone { ok, signal, warn, muted }

class NewUiBuildStatus {
  const NewUiBuildStatus({
    required this.label,
    required this.tone,
    this.leading = '✓',
  });

  final String label;
  final NewUiBuildStatusTone tone;
  final String leading;
}

/// Status badge for browse cards — Optimized / Filled in / Ready / Not filled.
NewUiBuildStatus resolveNewUiBuildStatus({
  required MockBuild build,
  FillInSavedBuildPlan? fillInPlan,
  List<MockSetReadiness> readinessRows = const [],
}) {
  if (isAutoBackupBuild(build)) {
    return const NewUiBuildStatus(
      label: 'Auto backup',
      tone: NewUiBuildStatusTone.signal,
      leading: '',
    );
  }
  if (isMockBuildOptimized(build)) {
    return const NewUiBuildStatus(
      label: 'Optimized',
      tone: NewUiBuildStatusTone.signal,
    );
  }
  final filled = buildsMockHasFillIn(fillInPlan) ||
      build.slots.any((s) => s.filledIn);
  if (filled) {
    return const NewUiBuildStatus(
      label: 'Filled in',
      tone: NewUiBuildStatusTone.ok,
    );
  }
  final rows = readinessRows.where((r) => build.setIds.contains(r.setId));
  if (rows.any((r) => r.status == MockReadiness.ready)) {
    return const NewUiBuildStatus(
      label: 'Ready',
      tone: NewUiBuildStatusTone.ok,
    );
  }
  return const NewUiBuildStatus(
    label: 'Not filled in yet',
    tone: NewUiBuildStatusTone.warn,
    leading: '⚠',
  );
}

class NewUiStatusBadge extends StatelessWidget {
  const NewUiStatusBadge({
    super.key,
    required this.status,
  });

  final NewUiBuildStatus status;

  @override
  Widget build(BuildContext context) {
    final tokens = NewUiTokens.of(context);
    final (Color fg, Color line) = switch (status.tone) {
      NewUiBuildStatusTone.signal => (tokens.signal, tokens.signal),
      NewUiBuildStatusTone.ok => (
          const Color(0xFF2EE6A6),
          const Color(0xFF2EE6A6),
        ),
      NewUiBuildStatusTone.warn => (
          const Color(0xFFF5C542),
          const Color(0xFFF5C542),
        ),
      NewUiBuildStatusTone.muted => (tokens.muted, tokens.hairlineStrong),
    };
    return Container(
      key: Key('new_ui_status_${status.label.toLowerCase().replaceAll(' ', '_')}'),
      padding: const EdgeInsets.symmetric(horizontal: 5, vertical: 1),
      decoration: BoxDecoration(
        border: Border.all(color: line.withValues(alpha: 0.55)),
        borderRadius: BorderRadius.circular(2),
      ),
      child: Text(
        status.leading.trim().isEmpty
            ? status.label
            : '${status.leading} ${status.label}',
        style: TextStyle(
          color: fg,
          fontSize: 10,
          fontWeight: FontWeight.w600,
        ),
      ),
    );
  }
}
