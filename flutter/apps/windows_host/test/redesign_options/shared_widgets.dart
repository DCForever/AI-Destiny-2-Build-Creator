import 'package:flutter/material.dart';

import 'palette.dart';

class MockSection extends StatelessWidget {
  const MockSection({
    super.key,
    required this.palette,
    required this.title,
    required this.child,
  });

  final RedesignPalette palette;
  final String title;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: palette.surface,
        border: Border.all(color: palette.line),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(
            title,
            style: TextStyle(
              color: palette.fg,
              fontSize: 14,
              fontWeight: FontWeight.w700,
            ),
          ),
          const SizedBox(height: 10),
          child,
        ],
      ),
    );
  }
}

class MockFilterChip extends StatelessWidget {
  const MockFilterChip({
    super.key,
    required this.label,
    required this.palette,
    this.active = false,
  });

  final String label;
  final RedesignPalette palette;
  final bool active;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
      decoration: BoxDecoration(
        color: active ? palette.accent : palette.raised,
        border: Border.all(color: active ? palette.accent : palette.line),
      ),
      child: Text(
        label,
        style: TextStyle(
          color: active ? palette.surface : palette.fg,
          fontSize: 11,
          fontWeight: FontWeight.w600,
        ),
      ),
    );
  }
}

/// Settings body shared by both options — Sign in stays a filled CTA.
class SettingsMockBody extends StatelessWidget {
  const SettingsMockBody({
    super.key,
    required this.palette,
    required this.optionKeyPrefix,
  });

  final RedesignPalette palette;
  final String optionKeyPrefix;

  @override
  Widget build(BuildContext context) {
    return ListView(
      padding: const EdgeInsets.all(16),
      children: [
        Text(
          'Settings',
          style: TextStyle(
            color: palette.fg,
            fontSize: 18,
            fontWeight: FontWeight.w700,
          ),
        ),
        const SizedBox(height: 12),
        MockSection(
          palette: palette,
          title: 'Bungie account',
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                'Public + PKCE. Sign-in stays visible — never buried.',
                style: TextStyle(color: palette.muted, fontSize: 12),
              ),
              const SizedBox(height: 12),
              Row(
                children: [
                  FilledButton(
                    key: Key('${optionKeyPrefix}_sign_in'),
                    onPressed: () {},
                    style: FilledButton.styleFrom(
                      backgroundColor: palette.accent,
                      foregroundColor: palette.accent.computeLuminance() > 0.5
                          ? palette.bg
                          : palette.surface,
                      minimumSize: const Size(140, 40),
                    ),
                    child: const Text('Sign in to Bungie'),
                  ),
                  const SizedBox(width: 10),
                  OutlinedButton(
                    key: Key('${optionKeyPrefix}_sign_out'),
                    onPressed: () {},
                    style: OutlinedButton.styleFrom(
                      foregroundColor: palette.danger,
                      side: BorderSide(color: palette.danger),
                      minimumSize: const Size(100, 40),
                    ),
                    child: const Text('Sign out'),
                  ),
                ],
              ),
            ],
          ),
        ),
        const SizedBox(height: 12),
        MockSection(
          palette: palette,
          title: 'Inventory',
          child: Row(
            children: [
              OutlinedButton(
                key: Key('${optionKeyPrefix}_inventory_sync'),
                onPressed: () {},
                child: const Text('Sync inventory'),
              ),
              const SizedBox(width: 12),
              Text(
                'Last sync: never (fixture)',
                style: TextStyle(color: palette.muted, fontSize: 12),
              ),
            ],
          ),
        ),
        const SizedBox(height: 12),
        MockSection(
          palette: palette,
          title: 'DIM Armor CSV / matrix path',
          child: Text(
            'Paths stay in Settings; no silent writes in this mockup.',
            style: TextStyle(color: palette.muted, fontSize: 12),
          ),
        ),
      ],
    );
  }
}
