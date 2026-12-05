import 'package:flutter/material.dart';

import 'fixtures.dart';
import 'palette.dart';
import 'shared_widgets.dart';
import 'shell.dart';

/// Option B — Destiny-style gallery with subclass color accents.
class OptionBBuildsScreen extends StatelessWidget {
  const OptionBBuildsScreen({super.key});

  static const shotKey = Key('option_b_builds');

  @override
  Widget build(BuildContext context) {
    final p = RedesignPalette.darkGallery();
    return KeyedSubtree(
      key: shotKey,
      child: Theme(
        data: p.theme(),
        child: RedesignShell(
          palette: p,
          optionLabel: 'OPTION B · subclass gallery',
          nav: RedesignNav.builds,
          banner: 'Fixture mockup — not production UI',
          body: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              _GalleryFilterBar(palette: p),
              Expanded(
                child: GridView.builder(
                  padding: const EdgeInsets.all(16),
                  gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
                    crossAxisCount: 3,
                    mainAxisSpacing: 12,
                    crossAxisSpacing: 12,
                    childAspectRatio: 1.55,
                  ),
                  itemCount: kMockBuilds.length,
                  itemBuilder: (context, i) {
                    final b = kMockBuilds[i];
                    return _BuildCard(palette: p, mockBuild: b);
                  },
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class OptionBBuildDetailScreen extends StatelessWidget {
  const OptionBBuildDetailScreen({super.key});

  static const shotKey = Key('option_b_detail');

  @override
  Widget build(BuildContext context) {
    final p = RedesignPalette.darkGallery();
    final mockBuild = kMockBuilds.first;
    final accent = p.elementColor(mockBuild.element);
    return KeyedSubtree(
      key: shotKey,
      child: Theme(
        data: p.theme(),
        child: RedesignShell(
          palette: p,
          optionLabel: 'OPTION B · subclass gallery',
          nav: RedesignNav.builds,
          banner: 'Fixture mockup — not production UI',
          body: ListView(
            padding: EdgeInsets.zero,
            children: [
              Container(
                height: 120,
                decoration: BoxDecoration(
                  gradient: LinearGradient(
                    colors: [
                      accent.withValues(alpha: 0.55),
                      p.bg,
                    ],
                    begin: Alignment.topLeft,
                    end: Alignment.bottomRight,
                  ),
                ),
                padding: const EdgeInsets.fromLTRB(20, 20, 20, 12),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      elementLabel(mockBuild.element).toUpperCase(),
                      style: TextStyle(
                        color: accent,
                        fontSize: 11,
                        fontWeight: FontWeight.w800,
                        letterSpacing: 1.2,
                      ),
                    ),
                    const SizedBox(height: 6),
                    Text(
                      mockBuild.name,
                      key: const Key('option_b_detail_title'),
                      style: TextStyle(
                        color: p.fg,
                        fontSize: 22,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                    Text(
                      '${mockBuild.exotic} · ${mockBuild.setName}',
                      style: TextStyle(color: p.muted, fontSize: 13),
                    ),
                  ],
                ),
              ),
              Padding(
                padding: const EdgeInsets.all(16),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Row(
                      children: [
                        FilledButton.icon(
                          key: const Key('option_b_dim_link'),
                          onPressed: () {},
                          icon: const Icon(Icons.open_in_new, size: 16),
                          label: const Text('Open DIM loadout'),
                          style: FilledButton.styleFrom(
                            backgroundColor: accent,
                            foregroundColor: p.bg,
                          ),
                        ),
                        const SizedBox(width: 10),
                        Text(
                          mockBuild.dimShareId,
                          style: TextStyle(color: p.muted, fontSize: 12),
                        ),
                      ],
                    ),
                    const SizedBox(height: 16),
                    Text(
                      'Armor optimizer',
                      style: TextStyle(
                        color: p.fg,
                        fontSize: 15,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    const SizedBox(height: 8),
                    Wrap(
                      spacing: 8,
                      runSpacing: 8,
                      children: [
                        for (final row in kMockArmorPool)
                          Container(
                            width: 280,
                            padding: const EdgeInsets.all(10),
                            decoration: BoxDecoration(
                              color: p.surface,
                              border: Border(
                                left: BorderSide(color: accent, width: 3),
                              ),
                            ),
                            child: Text(
                              row,
                              style: TextStyle(color: p.fg, fontSize: 12),
                            ),
                          ),
                      ],
                    ),
                    const SizedBox(height: 14),
                    Row(
                      children: [
                        OutlinedButton(
                          key: const Key('option_b_optimize'),
                          onPressed: () {},
                          style: OutlinedButton.styleFrom(
                            foregroundColor: accent,
                            side: BorderSide(color: accent),
                          ),
                          child: const Text('Optimize'),
                        ),
                        const SizedBox(width: 8),
                        OutlinedButton(
                          onPressed: () {},
                          child: const Text('Fill In'),
                        ),
                        const SizedBox(width: 8),
                        FilledButton(
                          key: const Key('option_b_apply'),
                          onPressed: null,
                          style: FilledButton.styleFrom(
                            disabledBackgroundColor:
                                p.danger.withValues(alpha: 0.4),
                            disabledForegroundColor: p.fg,
                          ),
                          child: const Text('Apply to character'),
                        ),
                      ],
                    ),
                    const SizedBox(height: 6),
                    Text(
                      'Apply disabled: sign in required (visible gate — not hidden).',
                      style: TextStyle(color: p.danger, fontSize: 11),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class OptionBCatalogScreen extends StatelessWidget {
  const OptionBCatalogScreen({super.key});

  static const shotKey = Key('option_b_catalog');

  @override
  Widget build(BuildContext context) {
    final p = RedesignPalette.darkGallery();
    return KeyedSubtree(
      key: shotKey,
      child: Theme(
        data: p.theme(),
        child: RedesignShell(
          palette: p,
          optionLabel: 'OPTION B · subclass gallery',
          nav: RedesignNav.catalog,
          banner: 'Fixture mockup — not production UI',
          body: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 14, 16, 8),
                child: Text(
                  'Catalog',
                  style: TextStyle(
                    color: p.fg,
                    fontSize: 18,
                    fontWeight: FontWeight.w800,
                  ),
                ),
              ),
              Expanded(
                child: GridView.builder(
                  padding: const EdgeInsets.all(16),
                  gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
                    crossAxisCount: 3,
                    mainAxisSpacing: 12,
                    crossAxisSpacing: 12,
                    childAspectRatio: 1.7,
                  ),
                  itemCount: kMockCatalog.length,
                  itemBuilder: (context, i) {
                    final item = kMockCatalog[i];
                    final accent = p.elementColor(item.element);
                    return Container(
                      key: Key('option_b_catalog_${item.name}'),
                      decoration: BoxDecoration(
                        color: p.surface,
                        border: Border(
                          top: BorderSide(color: accent, width: 3),
                        ),
                      ),
                      padding: const EdgeInsets.all(12),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            item.name,
                            style: TextStyle(
                              color: p.fg,
                              fontSize: 14,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                          const SizedBox(height: 4),
                          Text(
                            item.slot,
                            style: TextStyle(color: p.muted, fontSize: 11),
                          ),
                          const Spacer(),
                          Text(
                            item.owned ? 'Owned' : 'Missing',
                            style: TextStyle(
                              color: item.owned ? p.success : p.warning,
                              fontSize: 12,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                        ],
                      ),
                    );
                  },
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class OptionBSettingsScreen extends StatelessWidget {
  const OptionBSettingsScreen({super.key});

  static const shotKey = Key('option_b_settings');

  @override
  Widget build(BuildContext context) {
    final p = RedesignPalette.darkGallery();
    return KeyedSubtree(
      key: shotKey,
      child: Theme(
        data: p.theme(),
        child: RedesignShell(
          palette: p,
          optionLabel: 'OPTION B · subclass gallery',
          nav: RedesignNav.settings,
          banner: 'Fixture mockup — not production UI',
          body: SettingsMockBody(palette: p, optionKeyPrefix: 'option_b'),
        ),
      ),
    );
  }
}

class _GalleryFilterBar extends StatelessWidget {
  const _GalleryFilterBar({required this.palette});

  final RedesignPalette palette;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.fromLTRB(16, 12, 16, 8),
      decoration: BoxDecoration(
        color: palette.surface,
        border: Border(bottom: BorderSide(color: palette.line)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            'Builds gallery',
            style: TextStyle(
              color: palette.fg,
              fontSize: 16,
              fontWeight: FontWeight.w800,
            ),
          ),
          const SizedBox(height: 8),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              for (final e in MockElement.values)
                Container(
                  padding:
                      const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
                  decoration: BoxDecoration(
                    color: palette.elementColor(e).withValues(alpha: 0.18),
                    border: Border.all(color: palette.elementColor(e)),
                  ),
                  child: Text(
                    elementLabel(e),
                    style: TextStyle(
                      color: palette.elementColor(e),
                      fontSize: 11,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ),
            ],
          ),
        ],
      ),
    );
  }
}

class _BuildCard extends StatelessWidget {
  const _BuildCard({required this.palette, required this.mockBuild});

  final RedesignPalette palette;
  final MockBuild mockBuild;

  @override
  Widget build(BuildContext context) {
    final accent = palette.elementColor(mockBuild.element);
    return Container(
      key: Key('option_b_build_card_${mockBuild.id}'),
      decoration: BoxDecoration(
        color: palette.surface,
        border: Border(left: BorderSide(color: accent, width: 4)),
      ),
      padding: const EdgeInsets.all(12),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            elementLabel(mockBuild.element).toUpperCase(),
            style: TextStyle(
              color: accent,
              fontSize: 10,
              fontWeight: FontWeight.w800,
              letterSpacing: 0.8,
            ),
          ),
          const SizedBox(height: 6),
          Text(
            mockBuild.name,
            maxLines: 2,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(
              color: palette.fg,
              fontSize: 14,
              fontWeight: FontWeight.w700,
            ),
          ),
          const SizedBox(height: 4),
          Text(
            mockBuild.exotic,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(color: palette.muted, fontSize: 12),
          ),
          const Spacer(),
          Row(
            children: [
              Text(
                mockBuild.readiness,
                style: TextStyle(
                  color: mockBuild.readiness == 'Ready'
                      ? palette.success
                      : palette.warning,
                  fontSize: 11,
                  fontWeight: FontWeight.w700,
                ),
              ),
              const Spacer(),
              Icon(Icons.chevron_right, color: accent, size: 18),
            ],
          ),
        ],
      ),
    );
  }
}
