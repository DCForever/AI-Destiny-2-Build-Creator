import 'package:flutter/material.dart';

import '../theme/new_ui_tokens.dart';
import '../widgets/new_ui_bungie_icon.dart';
import 'new_ui_focus_stats.dart';
import 'new_ui_stat_icons.dart';

/// Focus-stat chip: optional Armor 3.0 glyph + label + optional gold "100+".
///
/// Glyph comes from [newUiOfficialStatVisual] (DestinyStatDefinition icon
/// paths via [NewUiBungieIcon] → packaged bungie-content / bungie.net CDN).
/// Letter fallback only when the path is unresolved offline. Unknown labels
/// stay text-only — never invent art.
class NewUiFocusStatChip extends StatelessWidget {
  const NewUiFocusStatChip({
    super.key,
    required this.label,
    required this.value,
  });

  final String label;
  final int value;

  @override
  Widget build(BuildContext context) {
    final tokens = NewUiTokens.of(context);
    final showPlus = newUiStatShows100Plus(value);
    final visual = newUiOfficialStatVisual(label);
    return Semantics(
      label: showPlus ? '$label 100+' : label,
      child: Container(
        key: Key('new_ui_focus_stat_${label.toLowerCase()}'),
        padding: const EdgeInsets.symmetric(
          horizontal: NewUiTokens.spaceSm,
          vertical: 2,
        ),
        decoration: BoxDecoration(
          border: Border.all(color: tokens.hairlineStrong),
          borderRadius: BorderRadius.circular(2),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            if (visual != null) ...[
              NewUiBungieIcon(
                key: Key('new_ui_focus_stat_icon_${label.toLowerCase()}'),
                pathOrUrl: visual.iconPath,
                size: 11,
                semanticLabel: label,
                fallback: Text(
                  label.isNotEmpty ? label[0].toUpperCase() : '?',
                  style: TextStyle(
                    fontSize: 11 * 0.7,
                    height: 1,
                    color: visual.color,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ),
              const SizedBox(width: 3),
            ],
            Text(
              label,
              style: TextStyle(
                color: tokens.foreground,
                fontSize: 10.5,
                fontWeight: FontWeight.w600,
                letterSpacing: 0.3,
              ),
            ),
            if (showPlus) ...[
              const SizedBox(width: NewUiTokens.spaceXs),
              Container(
                key: Key('new_ui_focus_stat_100plus_${label.toLowerCase()}'),
                padding: const EdgeInsets.symmetric(horizontal: 3, vertical: 0),
                decoration: BoxDecoration(
                  border: Border.all(
                    color: tokens.tier100Plus.withValues(alpha: 0.6),
                  ),
                ),
                child: Text(
                  '100+',
                  style: TextStyle(
                    color: tokens.tier100Plus,
                    fontSize: 9.5,
                    fontFamily: 'monospace',
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }
}
