import 'package:destiny2_ui_flutter/destiny2_ui_flutter.dart';
import 'package:flutter/material.dart';

import '../theme/new_ui_tokens.dart';

/// Compact subclass label chip with element-colored border (card footer).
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
    return Container(
      key: Key('new_ui_subclass_chip_${subclass.toLowerCase()}'),
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
      decoration: BoxDecoration(
        border: Border.all(color: ink.withValues(alpha: 0.7)),
        borderRadius: BorderRadius.circular(2),
      ),
      child: Text(
        subclass,
        style: TextStyle(
          color: ink,
          fontSize: 11,
          fontWeight: FontWeight.w600,
        ),
      ),
    );
  }
}

/// One-tap subclass filter chip with element ink (rail).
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
        color: selected ? ink.withValues(alpha: 0.18) : Colors.transparent,
        child: InkWell(
          key: Key('new_ui_subclass_filter_${label.toLowerCase()}'),
          onTap: onPressed,
          child: Container(
            width: 28,
            height: 28,
            alignment: Alignment.center,
            decoration: BoxDecoration(
              border: Border.all(
                color: selected ? ink : tokens.hairlineStrong,
                width: selected ? 1.5 : 1,
              ),
              borderRadius: BorderRadius.circular(2),
            ),
            child: visual == null
                ? Text(
                    label[0],
                    style: TextStyle(color: ink, fontSize: 11),
                  )
                : DestinyOfficialIcon(
                    visual: visual,
                    size: 14,
                    semanticLabel: label,
                  ),
          ),
        ),
      ),
    );
  }
}
