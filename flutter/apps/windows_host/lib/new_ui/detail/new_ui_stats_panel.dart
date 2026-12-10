import 'package:flutter/material.dart';

import '../../builds_mock/builds_mock_models.dart';
import '../theme/new_ui_tokens.dart';
import '../widgets/stat_bar_200.dart';

/// Overview STATS column — one [StatBar200] per [MockStatId] in order.
///
/// [targets] only contains stats with a real soft target. Missing keys mean
/// no target → value reads `N / 200` with no shortfall cue.
class NewUiStatsPanel extends StatelessWidget {
  const NewUiStatsPanel({
    super.key,
    required this.stats,
    this.targets = const {},
    this.unavailableReason,
  });

  final List<MockStatTotal> stats;

  /// Soft targets by [MockStatId]. Absent keys = no target.
  final Map<MockStatId, int> targets;
  final String? unavailableReason;

  @override
  Widget build(BuildContext context) {
    final tokens = NewUiTokens.of(context);
    final byId = <MockStatId, int>{
      for (final s in stats) s.id: s.value,
    };
    var shortCount = 0;
    for (final id in kMockStatOrder) {
      final value = byId[id] ?? 0;
      final target = targets[id];
      if (target != null && value < target) shortCount++;
    }
    final status = shortCount == 0
        ? 'All targets met'
        : '$shortCount below target';

    return Column(
      key: const Key('new_ui_stats_panel'),
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Row(
          children: [
            Text(
              'STATS',
              style: TextStyle(
                color: tokens.foreground,
                fontSize: 10,
                fontWeight: FontWeight.w700,
                letterSpacing: 0.6,
              ),
            ),
            const Spacer(),
            Text(
              status,
              key: const Key('new_ui_stats_status'),
              style: TextStyle(
                color: shortCount == 0 ? tokens.muted : tokens.tier100Plus,
                fontSize: 10.5,
              ),
            ),
          ],
        ),
        if ((unavailableReason ?? '').trim().isNotEmpty) ...[
          const SizedBox(height: NewUiTokens.spaceXs),
          Text(
            unavailableReason!.trim(),
            style: TextStyle(color: tokens.muted, fontSize: 10.5),
          ),
        ],
        const SizedBox(height: NewUiTokens.spaceXs),
        for (final id in kMockStatOrder)
          StatBar200(
            key: Key('new_ui_stat_bar_${id.name}'),
            label: mockStatLabel(id),
            value: byId[id] ?? 0,
            target: targets[id],
            statId: id,
          ),
        const SizedBox(height: NewUiTokens.spaceXs),
        Divider(height: 1, thickness: 1, color: tokens.hairline),
        const SizedBox(height: NewUiTokens.spaceXs),
        Text(
          // Plain legend — no "batch" / "start of secondary" jargon.
          'Each row: Target N · current tier (value ÷ 10). '
          'Dashed outline = short of target.',
          key: const Key('new_ui_stats_legend'),
          style: TextStyle(color: tokens.muted, fontSize: 9.5, height: 1.2),
        ),
      ],
    );
  }
}
