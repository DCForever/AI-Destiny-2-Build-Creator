import 'package:flutter/material.dart';

import 'fixtures.dart';
import 'palette.dart';
import 'shared_widgets.dart';
import 'shell.dart';

/// Option A — dense power-user: persistent list + detail pane, table filters.
class OptionABuildsScreen extends StatelessWidget {
  const OptionABuildsScreen({super.key});

  static const shotKey = Key('option_a_builds');

  @override
  Widget build(BuildContext context) {
    final p = RedesignPalette.light();
    final selected = kMockBuilds.first;
    return KeyedSubtree(
      key: shotKey,
      child: Theme(
        data: p.theme(),
        child: RedesignShell(
          palette: p,
          optionLabel: 'OPTION A · dense dual-pane',
          nav: RedesignNav.builds,
          banner: 'Fixture mockup — not production UI',
          body: Row(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              SizedBox(
                width: 420,
                child: _BuildsListPane(palette: p, selectedId: selected.id),
              ),
              VerticalDivider(width: 1, color: p.line),
              Expanded(
                  child: _BuildDetailPane(palette: p, mockBuild: selected)),
            ],
          ),
        ),
      ),
    );
  }
}

class OptionACatalogScreen extends StatelessWidget {
  const OptionACatalogScreen({super.key});

  static const shotKey = Key('option_a_catalog');

  @override
  Widget build(BuildContext context) {
    final p = RedesignPalette.light();
    final selected = kMockCatalog.first;
    return KeyedSubtree(
      key: shotKey,
      child: Theme(
        data: p.theme(),
        child: RedesignShell(
          palette: p,
          optionLabel: 'OPTION A · dense dual-pane',
          nav: RedesignNav.catalog,
          banner: 'Fixture mockup — not production UI',
          body: Row(
            children: [
              SizedBox(
                width: 460,
                child: _CatalogListPane(palette: p, selected: selected.name),
              ),
              VerticalDivider(width: 1, color: p.line),
              Expanded(child: _CatalogDetailPane(palette: p, item: selected)),
            ],
          ),
        ),
      ),
    );
  }
}

class OptionASettingsScreen extends StatelessWidget {
  const OptionASettingsScreen({super.key});

  static const shotKey = Key('option_a_settings');

  @override
  Widget build(BuildContext context) {
    final p = RedesignPalette.light();
    return KeyedSubtree(
      key: shotKey,
      child: Theme(
        data: p.theme(),
        child: RedesignShell(
          palette: p,
          optionLabel: 'OPTION A · dense dual-pane',
          nav: RedesignNav.settings,
          banner: 'Fixture mockup — not production UI',
          body: SettingsMockBody(palette: p, optionKeyPrefix: 'option_a'),
        ),
      ),
    );
  }
}

class _BuildsListPane extends StatelessWidget {
  const _BuildsListPane({required this.palette, required this.selectedId});

  final RedesignPalette palette;
  final String selectedId;

  @override
  Widget build(BuildContext context) {
    return ColoredBox(
      color: palette.surface,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(12, 10, 12, 6),
            child: Row(
              children: [
                Text(
                  'Builds',
                  style: TextStyle(
                    color: palette.fg,
                    fontSize: 16,
                    fontWeight: FontWeight.w700,
                  ),
                ),
                const SizedBox(width: 8),
                Text(
                  '1,700',
                  style: TextStyle(color: palette.muted, fontSize: 12),
                ),
                const Spacer(),
                Icon(Icons.view_list, size: 18, color: palette.accent),
              ],
            ),
          ),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 12),
            child: TextField(
              readOnly: true,
              decoration: InputDecoration(
                isDense: true,
                hintText: 'Filter name, exotic, set…',
                hintStyle: TextStyle(color: palette.muted, fontSize: 12),
                prefixIcon: Icon(Icons.search, size: 18, color: palette.muted),
                filled: true,
                fillColor: palette.raised,
                border: OutlineInputBorder(
                  borderSide: BorderSide(color: palette.line),
                ),
                contentPadding: const EdgeInsets.symmetric(vertical: 8),
              ),
            ),
          ),
          const SizedBox(height: 8),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 12),
            child: Wrap(
              spacing: 6,
              runSpacing: 6,
              children: [
                MockFilterChip(label: 'Exotic', palette: palette, active: true),
                MockFilterChip(label: 'Subclass', palette: palette),
                MockFilterChip(label: 'Set', palette: palette),
                MockFilterChip(label: 'Ready', palette: palette, active: true),
              ],
            ),
          ),
          const SizedBox(height: 8),
          Container(
            color: palette.raised,
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
            child: Row(
              children: [
                _header('Name', 3),
                _header('Exotic', 2),
                _header('El', 1),
                _header('Status', 1),
              ],
            ),
          ),
          Expanded(
            child: ListView.builder(
              itemCount: kMockBuilds.length,
              itemBuilder: (context, i) {
                final b = kMockBuilds[i];
                final selected = b.id == selectedId;
                return Container(
                  key: Key('option_a_build_row_${b.id}'),
                  color: selected
                      ? palette.accent.withValues(alpha: 0.08)
                      : (i.isEven ? palette.surface : palette.bg),
                  padding:
                      const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                  child: Row(
                    children: [
                      Expanded(
                        flex: 3,
                        child: Text(
                          b.name,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            color: palette.fg,
                            fontSize: 12,
                            fontWeight:
                                selected ? FontWeight.w700 : FontWeight.w500,
                          ),
                        ),
                      ),
                      Expanded(
                        flex: 2,
                        child: Text(
                          b.exotic,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style:
                              TextStyle(color: palette.muted, fontSize: 11),
                        ),
                      ),
                      Expanded(
                        child: Text(
                          elementLabel(b.element),
                          style: TextStyle(
                            color: palette.elementColor(b.element),
                            fontSize: 11,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                      ),
                      Expanded(
                        child: Text(
                          b.readiness,
                          style: TextStyle(
                            color: b.readiness == 'Ready'
                                ? palette.success
                                : palette.warning,
                            fontSize: 11,
                          ),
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
    );
  }

  Widget _header(String label, int flex) => Expanded(
        flex: flex,
        child: Text(
          label.toUpperCase(),
          style: TextStyle(
            color: palette.muted,
            fontSize: 10,
            fontWeight: FontWeight.w700,
            letterSpacing: 0.4,
          ),
        ),
      );
}

class _BuildDetailPane extends StatelessWidget {
  const _BuildDetailPane({required this.palette, required this.mockBuild});

  final RedesignPalette palette;
  final MockBuild mockBuild;

  @override
  Widget build(BuildContext context) {
    return ColoredBox(
      color: palette.bg,
      child: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      mockBuild.name,
                      key: const Key('option_a_detail_title'),
                      style: TextStyle(
                        color: palette.fg,
                        fontSize: 20,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      '${mockBuild.exotic} · ${elementLabel(mockBuild.element)} · ${mockBuild.setName}',
                      style: TextStyle(color: palette.muted, fontSize: 13),
                    ),
                  ],
                ),
              ),
              FilledButton.icon(
                key: const Key('option_a_dim_link'),
                onPressed: () {},
                icon: const Icon(Icons.open_in_new, size: 16),
                label: const Text('Open DIM'),
                style: FilledButton.styleFrom(
                  backgroundColor: palette.accent,
                  foregroundColor: palette.surface,
                ),
              ),
            ],
          ),
          const SizedBox(height: 8),
          Text(
            'Share: ${mockBuild.dimShareId}',
            style: TextStyle(color: palette.muted, fontSize: 12),
          ),
          const SizedBox(height: 16),
          MockSection(
            palette: palette,
            title: 'Armor · local optimizer',
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                for (final row in kMockArmorPool)
                  Padding(
                    padding: const EdgeInsets.only(bottom: 6),
                    child: Row(
                      children: [
                        Icon(Icons.shield_outlined,
                            size: 14, color: palette.muted),
                        const SizedBox(width: 8),
                        Expanded(
                          child: Text(
                            row,
                            style:
                                TextStyle(color: palette.fg, fontSize: 12),
                          ),
                        ),
                      ],
                    ),
                  ),
                const SizedBox(height: 8),
                Row(
                  children: [
                    OutlinedButton(
                      key: const Key('option_a_optimize'),
                      onPressed: () {},
                      child: const Text('Optimize'),
                    ),
                    const SizedBox(width: 8),
                    OutlinedButton(
                      onPressed: () {},
                      child: const Text('Fill In'),
                    ),
                    const SizedBox(width: 8),
                    FilledButton(
                      key: const Key('option_a_apply'),
                      onPressed: null,
                      style: FilledButton.styleFrom(
                        disabledBackgroundColor:
                            palette.danger.withValues(alpha: 0.35),
                        disabledForegroundColor: palette.fg,
                      ),
                      child: const Text('Apply to character'),
                    ),
                  ],
                ),
                const SizedBox(height: 6),
                Text(
                  'Apply disabled: sign in required (visible gate — not hidden).',
                  style: TextStyle(color: palette.danger, fontSize: 11),
                ),
              ],
            ),
          ),
          const SizedBox(height: 12),
          MockSection(
            palette: palette,
            title: 'Weapons',
            child: Text(
              'Kinetic · Energy · Heavy  ·  fixture rolls only',
              style: TextStyle(color: palette.muted, fontSize: 12),
            ),
          ),
        ],
      ),
    );
  }
}

class _CatalogListPane extends StatelessWidget {
  const _CatalogListPane({required this.palette, required this.selected});

  final RedesignPalette palette;
  final String selected;

  @override
  Widget build(BuildContext context) {
    return ColoredBox(
      color: palette.surface,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Padding(
            padding: const EdgeInsets.all(12),
            child: Text(
              'Catalog · Weapons',
              style: TextStyle(
                color: palette.fg,
                fontSize: 16,
                fontWeight: FontWeight.w700,
              ),
            ),
          ),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 12),
            child: Wrap(
              spacing: 6,
              children: [
                MockFilterChip(label: 'Owned', palette: palette, active: true),
                MockFilterChip(label: 'Energy', palette: palette),
                MockFilterChip(label: 'Hand Cannon', palette: palette),
              ],
            ),
          ),
          const SizedBox(height: 8),
          Expanded(
            child: ListView(
              children: [
                for (final item in kMockCatalog)
                  Container(
                    key: Key('option_a_catalog_${item.name}'),
                    color: item.name == selected
                        ? palette.accent.withValues(alpha: 0.08)
                        : null,
                    padding: const EdgeInsets.symmetric(
                        horizontal: 12, vertical: 10),
                    child: Row(
                      children: [
                        Icon(
                          item.owned
                              ? Icons.check_circle
                              : Icons.radio_button_unchecked,
                          size: 16,
                          color: item.owned ? palette.success : palette.muted,
                        ),
                        const SizedBox(width: 10),
                        Expanded(
                          child: Text(
                            item.name,
                            style: TextStyle(
                              color: palette.fg,
                              fontWeight: FontWeight.w600,
                              fontSize: 13,
                            ),
                          ),
                        ),
                        Text(
                          item.slot,
                          style:
                              TextStyle(color: palette.muted, fontSize: 11),
                        ),
                      ],
                    ),
                  ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _CatalogDetailPane extends StatelessWidget {
  const _CatalogDetailPane({required this.palette, required this.item});

  final RedesignPalette palette;
  final MockCatalogItem item;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.all(16),
      child: MockSection(
        palette: palette,
        title: item.name,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              '${item.slot} · ${elementLabel(item.element)}',
              style: TextStyle(color: palette.muted, fontSize: 13),
            ),
            const SizedBox(height: 8),
            Text(
              item.owned ? 'Owned in inventory fixture' : 'Not owned',
              style: TextStyle(
                color: item.owned ? palette.success : palette.warning,
                fontSize: 12,
                fontWeight: FontWeight.w600,
              ),
            ),
            const SizedBox(height: 12),
            Text(
              'Detail pane stays open while browsing — dense scan without card chrome.',
              style: TextStyle(color: palette.fg, fontSize: 12, height: 1.4),
            ),
          ],
        ),
      ),
    );
  }
}
