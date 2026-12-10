import 'package:destiny2_ui_flutter/destiny2_ui_flutter.dart';
import 'package:flutter/material.dart';

import '../theme/new_ui_tokens.dart';
import '../widgets/new_ui_bungie_icon.dart';

/// Compact subclass label chip with element-colored border (card footer).
///
/// When [officialElementVisual] resolves, shows the official element glyph
/// beside the name (same art as [NewUiSubclassFilterChip]). Unknown subclass
/// labels stay text-only.
///
/// Glyphs go through [NewUiBungieIcon] so [NewUiIconOverrideScope] can supply
/// a sync provider in tests without blanking non-overridden icons (null
/// provider → packaged [BungieContentIcon]).
class NewUiSubclassChip extends StatelessWidget {
  const NewUiSubclassChip({
    super.key,
    required this.subclass,
  });

  final String subclass;

  @override
  Widget build(BuildContext context) {
    final tokens = NewUiTokens.of(context);
    final visual = officialElementVisual(subclass);
    final ink = visual?.color ?? tokens.muted;
    final label = subclass.trim().isEmpty ? '—' : subclass.trim();
    return Container(
      key: Key('new_ui_subclass_chip_${subclass.toLowerCase()}'),
      padding: const EdgeInsets.symmetric(
        horizontal: NewUiTokens.spaceSm,
        vertical: 1,
      ),
      decoration: BoxDecoration(
        border: Border.all(color: ink.withValues(alpha: 0.7)),
        borderRadius: BorderRadius.circular(2),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (visual != null) ...[
            NewUiBungieIcon(
              key: Key('new_ui_subclass_chip_icon_${label.toLowerCase()}'),
              pathOrUrl: visual.iconPath,
              size: 10,
              semanticLabel: label,
              fallback: Center(
                child: Text(
                  label.isNotEmpty ? label[0].toUpperCase() : '?',
                  style: TextStyle(
                    fontSize: 7,
                    height: 1,
                    color: visual.color,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ),
            ),
            const SizedBox(width: 3),
          ],
          Text(
            label,
            style: TextStyle(
              color: ink,
              fontSize: 10.5,
              fontWeight: FontWeight.w600,
            ),
          ),
        ],
      ),
    );
  }
}

/// Compact labeled subclass filter chip (mockup: icon square + label).
class NewUiSubclassFilterChip extends StatelessWidget {
  const NewUiSubclassFilterChip({
    super.key,
    required this.label,
    required this.selected,
    required this.onPressed,
  });

  final String label;
  final bool selected;
  final VoidCallback onPressed;

  @override
  Widget build(BuildContext context) {
    final tokens = NewUiTokens.of(context);
    final visual = officialElementVisual(label);
    final ink = visual?.color ?? tokens.muted;
    return Semantics(
      button: true,
      selected: selected,
      label: '$label subclass filter',
      child: Material(
        type: MaterialType.transparency,
        child: InkWell(
          key: Key('new_ui_subclass_filter_${label.toLowerCase()}'),
          onTap: onPressed,
          child: Ink(
            decoration: BoxDecoration(
              color: selected ? ink.withValues(alpha: 0.18) : Colors.transparent,
              border: Border.all(
                color: selected ? ink : tokens.hairlineStrong,
                width: selected ? 1.5 : 1,
              ),
              borderRadius: BorderRadius.circular(2),
            ),
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 4),
              child: Row(
                children: [
                  if (visual != null)
                    NewUiBungieIcon(
                      pathOrUrl: visual.iconPath,
                      size: 10,
                      semanticLabel: label,
                    )
                  else
                    Container(width: 8, height: 8, color: ink),
                  const SizedBox(width: 3),
                  Expanded(
                    child: Text(
                      label,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        color: selected ? tokens.foreground : tokens.muted,
                        fontSize: 10,
                        fontWeight: FontWeight.w600,
                        height: 1,
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
