import 'package:flutter/material.dart';

import '../../builds_mock/builds_mock_models.dart';
import '../theme/new_ui_tokens.dart';

/// Set bonus cards for Overview. Inactive (unmet) bonuses render muted.
class NewUiSetBonusesPanel extends StatelessWidget {
  const NewUiSetBonusesPanel({
    super.key,
    required this.active,
    this.inactive = const [],
    this.summary,
  });

  final List<MockSetBonus> active;
  final List<MockSetBonus> inactive;
  final String? summary;

  @override
  Widget build(BuildContext context) {
    final tokens = NewUiTokens.of(context);
    if (active.isEmpty && inactive.isEmpty) {
      return const SizedBox.shrink();
    }
    final header = (summary ?? '').trim().isNotEmpty
        ? summary!.trim()
        : _defaultSummary(active);
    return Column(
      key: const Key('new_ui_set_bonuses'),
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Row(
          children: [
            Text(
              'SET BONUSES',
              style: TextStyle(
                color: tokens.foreground,
                fontSize: 10,
                fontWeight: FontWeight.w700,
                letterSpacing: 0.6,
              ),
            ),
            const Spacer(),
            if (header.isNotEmpty)
              Flexible(
                child: Text(
                  header,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  textAlign: TextAlign.right,
                  style: TextStyle(
                    color: tokens.muted,
                    fontSize: 10.5,
                  ),
                ),
              ),
          ],
        ),
        const SizedBox(height: NewUiTokens.spaceXs),
        for (final b in active) ...[
          _BonusCard(bonus: b, active: true),
          const SizedBox(height: NewUiTokens.spaceXs),
        ],
        for (final b in inactive) ...[
          _BonusCard(bonus: b, active: false),
          const SizedBox(height: NewUiTokens.spaceXs),
        ],
      ],
    );
  }

  static String _defaultSummary(List<MockSetBonus> active) {
    if (active.isEmpty) return '';
    return active.map((b) => '${b.pieces}pc ${b.setName}').join(' + ');
  }
}

class _BonusCard extends StatelessWidget {
  const _BonusCard({required this.bonus, required this.active});

  final MockSetBonus bonus;
  final bool active;

  @override
  Widget build(BuildContext context) {
    final tokens = NewUiTokens.of(context);
    final fg = active ? tokens.foreground : tokens.muted;
    final badge = active ? const Color(0xFF2EE6A6) : tokens.muted;
    return Opacity(
      opacity: active ? 1 : 0.55,
      child: Container(
        key: Key(
          'new_ui_set_bonus_${bonus.setId}_${bonus.tier}_${active ? 'on' : 'off'}',
        ),
        padding: const EdgeInsets.all(NewUiTokens.spaceMd),
        decoration: BoxDecoration(
          color: tokens.panelRaised,
          border: Border.all(color: tokens.hairline),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 1),
                  decoration: BoxDecoration(
                    border: Border.all(color: badge.withValues(alpha: 0.7)),
                    borderRadius: BorderRadius.circular(2),
                  ),
                  child: Text(
                    bonus.tier,
                    style: TextStyle(
                      color: badge,
                      fontSize: 10,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ),
                const SizedBox(width: NewUiTokens.spaceSm),
                Expanded(
                  child: Text(
                    bonus.text.trim().isNotEmpty
                        ? bonus.text.trim()
                        : bonus.setName,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      color: fg,
                      fontSize: 11.5,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ),
              ],
            ),
            if (bonus.text.trim().isNotEmpty &&
                bonus.setName.trim().isNotEmpty) ...[
              const SizedBox(height: NewUiTokens.spaceXs),
              Text(
                bonus.setName.trim(),
                style: TextStyle(
                  color: tokens.muted,
                  fontSize: 10.5,
                  height: 1.25,
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }
}
