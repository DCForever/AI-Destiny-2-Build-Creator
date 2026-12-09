import 'package:destiny2_manifest/destiny2_manifest.dart';
import 'package:flutter/material.dart';

import '../theme/new_ui_tokens.dart';

/// Include / exclude set chips — icon + text so state is not color alone.
class NewUiCatalogChips extends StatelessWidget {
  const NewUiCatalogChips({
    super.key,
    required this.labels,
    required this.facet,
    required this.onCycle,
    required this.visibleCount,
    required this.totalCount,
  });

  final List<String> labels;
  final FacetFilter facet;
  final ValueChanged<String> onCycle;
  final int visibleCount;
  final int totalCount;

  @override
  Widget build(BuildContext context) {
    final tokens = NewUiTokens.of(context);
    return Column(
      key: const Key('new_ui_catalog_chips'),
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Wrap(
          spacing: NewUiTokens.spaceXs,
          runSpacing: NewUiTokens.spaceXs,
          children: [
            for (final label in labels)
              _Chip(
                label: label,
                state: facetChipState(facet, label),
                onTap: () => onCycle(label),
              ),
          ],
        ),
        const SizedBox(height: NewUiTokens.spaceXs),
        Align(
          alignment: Alignment.centerRight,
          child: Text(
            '$visibleCount of $totalCount rows · click a set to include, '
            'again to exclude',
            key: const Key('new_ui_catalog_chip_hint'),
            style: TextStyle(color: tokens.muted, fontSize: 10.5),
          ),
        ),
      ],
    );
  }
}

class _Chip extends StatelessWidget {
  const _Chip({
    required this.label,
    required this.state,
    required this.onTap,
  });

  final String label;
  final FacetChipState state;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final tokens = NewUiTokens.of(context);
    final included = state == FacetChipState.include;
    final excluded = state == FacetChipState.exclude;
    final border = included || excluded ? tokens.signal : tokens.hairlineStrong;
    final prefix = included
        ? '+ '
        : excluded
            ? '− '
            : '';
    final icon = included
        ? Icons.add
        : excluded
            ? Icons.remove
            : null;
    return Material(
      color: included || excluded ? tokens.signalDim : Colors.transparent,
      child: InkWell(
        key: Key('new_ui_catalog_chip_$label'),
        onTap: onTap,
        child: Container(
          padding: const EdgeInsets.symmetric(
            horizontal: NewUiTokens.spaceSm,
            vertical: NewUiTokens.spaceXs,
          ),
          decoration: BoxDecoration(
            border: Border.all(color: border),
            borderRadius: BorderRadius.circular(2),
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              if (icon != null) ...[
                Icon(icon, size: 12, color: tokens.signal),
                const SizedBox(width: 2),
              ],
              Text(
                '$prefix$label',
                style: TextStyle(
                  color: tokens.foreground,
                  fontSize: 11.5,
                  fontWeight:
                      included || excluded ? FontWeight.w600 : FontWeight.w400,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
