import 'package:flutter/material.dart';

import 'palette.dart';

enum RedesignNav { builds, catalog, settings }

/// Shared desktop chrome for redesign mockups (not wired into app routes).
class RedesignShell extends StatelessWidget {
  const RedesignShell({
    super.key,
    required this.palette,
    required this.optionLabel,
    required this.nav,
    required this.body,
    this.banner,
  });

  final RedesignPalette palette;
  final String optionLabel;
  final RedesignNav nav;
  final Widget body;
  final String? banner;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: palette.bg,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          _TopBar(palette: palette, optionLabel: optionLabel),
          if (banner != null)
            Container(
              color: palette.warning.withValues(alpha: 0.18),
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 6),
              child: Text(
                banner!,
                style: TextStyle(
                  color: palette.fg,
                  fontSize: 12,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ),
          Expanded(
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                _Rail(palette: palette, nav: nav),
                Expanded(child: body),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _TopBar extends StatelessWidget {
  const _TopBar({required this.palette, required this.optionLabel});

  final RedesignPalette palette;
  final String optionLabel;

  @override
  Widget build(BuildContext context) {
    return Container(
      height: 44,
      padding: const EdgeInsets.symmetric(horizontal: 16),
      decoration: BoxDecoration(
        color: palette.surface,
        border: Border(bottom: BorderSide(color: palette.line)),
      ),
      child: Row(
        children: [
          Text(
            'Destiny 2 Build Creator',
            style: TextStyle(
              color: palette.fg,
              fontSize: 15,
              fontWeight: FontWeight.w700,
            ),
          ),
          const SizedBox(width: 12),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
            decoration: BoxDecoration(
              color: palette.raised,
              border: Border.all(color: palette.line),
            ),
            child: Text(
              optionLabel,
              style: TextStyle(
                color: palette.muted,
                fontSize: 11,
                fontWeight: FontWeight.w600,
              ),
            ),
          ),
          const Spacer(),
          Text(
            'Warlock · fixture · 1,700 builds',
            style: TextStyle(color: palette.muted, fontSize: 12),
          ),
        ],
      ),
    );
  }
}

class _Rail extends StatelessWidget {
  const _Rail({required this.palette, required this.nav});

  final RedesignPalette palette;
  final RedesignNav nav;

  @override
  Widget build(BuildContext context) {
    Widget item(RedesignNav id, IconData icon, String label) {
      final selected = nav == id;
      return Container(
        margin: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 10),
        decoration: BoxDecoration(
          color: selected ? palette.accent.withValues(alpha: 0.12) : null,
          border: Border(
            left: BorderSide(
              color: selected ? palette.accent : Colors.transparent,
              width: 3,
            ),
          ),
        ),
        child: Row(
          children: [
            Icon(icon, size: 18, color: selected ? palette.accent : palette.muted),
            const SizedBox(width: 10),
            Text(
              label,
              style: TextStyle(
                color: selected ? palette.fg : palette.muted,
                fontSize: 13,
                fontWeight: selected ? FontWeight.w700 : FontWeight.w500,
              ),
            ),
          ],
        ),
      );
    }

    return Container(
      width: 148,
      decoration: BoxDecoration(
        color: palette.surface,
        border: Border(right: BorderSide(color: palette.line)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          const SizedBox(height: 12),
          item(RedesignNav.builds, Icons.library_books_outlined, 'Builds'),
          item(RedesignNav.catalog, Icons.inventory_2_outlined, 'Catalog'),
          item(RedesignNav.settings, Icons.settings_outlined, 'Settings'),
          const Spacer(),
          Padding(
            padding: const EdgeInsets.all(12),
            child: Text(
              'MOCKUP ONLY',
              style: TextStyle(
                color: palette.muted,
                fontSize: 10,
                fontWeight: FontWeight.w700,
                letterSpacing: 0.6,
              ),
            ),
          ),
        ],
      ),
    );
  }
}
