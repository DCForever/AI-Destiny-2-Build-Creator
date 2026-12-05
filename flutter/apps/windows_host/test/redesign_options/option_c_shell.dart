import 'package:flutter/material.dart';

import 'option_c_tokens.dart';

enum OptionCNav { builds, catalog, settings }

/// Shell chrome matching Windows host Matte Flap rail (square, hairline).
class OptionCShell extends StatelessWidget {
  const OptionCShell({
    super.key,
    required this.nav,
    required this.body,
    required this.modeLabel,
  });

  final OptionCNav nav;
  final Widget body;
  final String modeLabel;

  @override
  Widget build(BuildContext context) {
    final t = OptionCScope.of(context);
    return Material(
      color: t.bg,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Container(
            height: 40,
            padding: const EdgeInsets.symmetric(horizontal: OptionCTokens.space12),
            decoration: BoxDecoration(
              color: t.surface,
              border: Border(bottom: BorderSide(color: t.line, width: OptionCTokens.rule)),
            ),
            child: Row(
              children: [
                Text(
                  'Destiny 2 Build Creator',
                  style: t.title(fontSize: OptionCTokens.typeBody),
                ),
                const SizedBox(width: OptionCTokens.space8),
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                  decoration: BoxDecoration(
                    color: t.surfaceRaised,
                    border: Border.all(color: t.line, width: OptionCTokens.rule),
                  ),
                  child: Text(
                    'OPTION C · flap grid · $modeLabel',
                    style: t.mono(fontSize: OptionCTokens.typeTag),
                  ),
                ),
                const Spacer(),
                Text(
                  'Warlock · fixture · 1,700 builds',
                  style: t.mono(),
                ),
              ],
            ),
          ),
          Container(
            color: t.warning.withValues(alpha: 0.14),
            padding: const EdgeInsets.symmetric(
              horizontal: OptionCTokens.space12,
              vertical: OptionCTokens.space4,
            ),
            child: Text(
              'Fixture mockup — not production UI',
              style: t.body(fontSize: OptionCTokens.typeMono, weight: FontWeight.w600),
            ),
          ),
          Expanded(
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                _Rail(nav: nav),
                Expanded(child: body),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _Rail extends StatelessWidget {
  const _Rail({required this.nav});

  final OptionCNav nav;

  @override
  Widget build(BuildContext context) {
    final t = OptionCScope.of(context);
    Widget item(OptionCNav id, IconData icon, String tip) {
      final selected = nav == id;
      return Tooltip(
        message: tip,
        child: Container(
          margin: const EdgeInsets.symmetric(vertical: OptionCTokens.space4),
          width: 40,
          height: 40,
          decoration: BoxDecoration(
            color: selected ? t.selectedWash : null,
            border: Border.all(
              color: selected ? t.accent : Colors.transparent,
              width: OptionCTokens.rule,
            ),
          ),
          child: Icon(icon, size: 20, color: selected ? t.accent : t.muted),
        ),
      );
    }

    return Container(
      width: OptionCTokens.railWidth,
      decoration: BoxDecoration(
        color: t.surface,
        border: Border(right: BorderSide(color: t.line, width: OptionCTokens.rule)),
      ),
      child: Column(
        children: [
          const SizedBox(height: OptionCTokens.space12),
          item(OptionCNav.builds, Icons.grid_view, 'Builds'),
          item(OptionCNav.catalog, Icons.inventory_2_outlined, 'Catalog'),
          item(OptionCNav.settings, Icons.settings_outlined, 'Settings'),
          const Spacer(),
          Padding(
            padding: const EdgeInsets.all(OptionCTokens.space8),
            child: Text('MOCK', style: t.displayLabel()),
          ),
        ],
      ),
    );
  }
}
