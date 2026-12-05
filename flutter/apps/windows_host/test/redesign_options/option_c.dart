import 'package:flutter/material.dart';

import 'fixtures.dart';
import 'option_c_shell.dart';
import 'option_c_tokens.dart';

/// Option C screens — Builds-grid aesthetic applied consistently.
Widget optionCApp({
  required OptionCTokens tokens,
  required Widget child,
}) {
  return OptionCScope(
    tokens: tokens,
    child: Theme(data: tokens.theme(), child: child),
  );
}

String _modeLabel(OptionCTokens t) => t.isDark ? 'dark' : 'light';

class OptionCBuildsScreen extends StatelessWidget {
  const OptionCBuildsScreen({super.key, required this.tokens});

  final OptionCTokens tokens;

  static Key shotKey(bool dark) =>
      Key(dark ? 'option_c_dark_builds' : 'option_c_light_builds');

  @override
  Widget build(BuildContext context) {
    return KeyedSubtree(
      key: shotKey(tokens.isDark),
      child: optionCApp(
        tokens: tokens,
        child: OptionCShell(
          nav: OptionCNav.builds,
          modeLabel: _modeLabel(tokens),
          body: const _BuildsGridBody(selectedId: 'fx-01'),
        ),
      ),
    );
  }
}

class OptionCBuildDetailScreen extends StatelessWidget {
  const OptionCBuildDetailScreen({super.key, required this.tokens});

  final OptionCTokens tokens;

  static Key shotKey(bool dark) =>
      Key(dark ? 'option_c_dark_detail' : 'option_c_light_detail');

  @override
  Widget build(BuildContext context) {
    return KeyedSubtree(
      key: shotKey(tokens.isDark),
      child: optionCApp(
        tokens: tokens,
        child: OptionCShell(
          nav: OptionCNav.builds,
          modeLabel: _modeLabel(tokens),
          body: _BuildDetailBody(mockBuild: kMockBuilds.first),
        ),
      ),
    );
  }
}

class OptionCCatalogScreen extends StatelessWidget {
  const OptionCCatalogScreen({super.key, required this.tokens});

  final OptionCTokens tokens;

  static Key shotKey(bool dark) =>
      Key(dark ? 'option_c_dark_catalog' : 'option_c_light_catalog');

  @override
  Widget build(BuildContext context) {
    return KeyedSubtree(
      key: shotKey(tokens.isDark),
      child: optionCApp(
        tokens: tokens,
        child: OptionCShell(
          nav: OptionCNav.catalog,
          modeLabel: _modeLabel(tokens),
          body: const _CatalogBody(),
        ),
      ),
    );
  }
}

class OptionCSettingsScreen extends StatelessWidget {
  const OptionCSettingsScreen({super.key, required this.tokens});

  final OptionCTokens tokens;

  static Key shotKey(bool dark) =>
      Key(dark ? 'option_c_dark_settings' : 'option_c_light_settings');

  @override
  Widget build(BuildContext context) {
    return KeyedSubtree(
      key: shotKey(tokens.isDark),
      child: optionCApp(
        tokens: tokens,
        child: OptionCShell(
          nav: OptionCNav.settings,
          modeLabel: _modeLabel(tokens),
          body: const _SettingsBody(),
        ),
      ),
    );
  }
}

class _BuildsGridBody extends StatelessWidget {
  const _BuildsGridBody({required this.selectedId});

  final String selectedId;

  @override
  Widget build(BuildContext context) {
    final t = OptionCScope.of(context);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Container(
          color: t.surface,
          padding: const EdgeInsets.fromLTRB(
            OptionCTokens.space12,
            OptionCTokens.space8,
            OptionCTokens.space12,
            OptionCTokens.space8,
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text('Builds', style: t.title(fontSize: OptionCTokens.typeBody)),
              const SizedBox(height: OptionCTokens.space6),
              TextField(
                readOnly: true,
                style: t.body(fontSize: OptionCTokens.typeMono),
                decoration: InputDecoration(
                  isDense: true,
                  hintText: 'Search name, exotic, set…',
                  hintStyle: t.mono(),
                  prefixIcon: Icon(Icons.search, size: 16, color: t.muted),
                  filled: true,
                  fillColor: t.surfaceRaised,
                  contentPadding: const EdgeInsets.symmetric(vertical: 8),
                  border: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(OptionCTokens.radius),
                    borderSide: BorderSide(color: t.line, width: OptionCTokens.rule),
                  ),
                  enabledBorder: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(OptionCTokens.radius),
                    borderSide: BorderSide(color: t.line, width: OptionCTokens.rule),
                  ),
                ),
              ),
              const SizedBox(height: OptionCTokens.space6),
              Wrap(
                spacing: OptionCTokens.space6,
                runSpacing: OptionCTokens.space4,
                children: [
                  for (final e in MockElement.values)
                    _FilterChip(
                      label: elementLabel(e),
                      active: e == MockElement.solar,
                      accent: t.elementColor(e),
                    ),
                ],
              ),
              const SizedBox(height: OptionCTokens.space6),
              Text(
                'Open a build for Armor pool and Optimize. Fixture grid only.',
                style: t.mono(fontSize: OptionCTokens.typeTag),
              ),
            ],
          ),
        ),
        Container(height: OptionCTokens.rule, color: t.line),
        Expanded(
          child: GridView.builder(
            padding: const EdgeInsets.all(OptionCTokens.space12),
            gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
              crossAxisCount: OptionCTokens.gridColumns,
              mainAxisExtent: OptionCTokens.cardHeight,
              mainAxisSpacing: OptionCTokens.space8,
              crossAxisSpacing: OptionCTokens.space8,
            ),
            itemCount: kMockBuilds.length,
            itemBuilder: (context, i) {
              final b = kMockBuilds[i];
              return _BuildCard(
                mockBuild: b,
                selected: b.id == selectedId,
                hovered: b.id == 'fx-02',
              );
            },
          ),
        ),
      ],
    );
  }
}

class _BuildCard extends StatelessWidget {
  const _BuildCard({
    required this.mockBuild,
    required this.selected,
    required this.hovered,
  });

  final MockBuild mockBuild;
  final bool selected;
  final bool hovered;

  @override
  Widget build(BuildContext context) {
    final t = OptionCScope.of(context);
    final borderColor = selected ? t.accent : t.line;
    final top = _topThree(mockBuild);
    return Material(
      key: Key('option_c_card_${mockBuild.id}'),
      color: hovered || selected ? t.surface : t.surfaceRaised,
      child: Container(
        decoration: BoxDecoration(
          border: Border.all(color: borderColor, width: OptionCTokens.rule),
        ),
        padding: const EdgeInsets.all(OptionCTokens.cardPad),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              children: [
                Expanded(
                  child: Text(
                    mockBuild.name,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: t.title(),
                  ),
                ),
                _StatusTag(readiness: mockBuild.readiness),
              ],
            ),
            Text(
              '${elementLabel(mockBuild.element)} · ${mockBuild.exotic}',
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: t.mono(
                color: t.elementColor(mockBuild.element),
              ),
            ),
            const SizedBox(height: OptionCTokens.space6),
            Text('EXOTIC ARMOR', style: t.displayLabel()),
            Text(
              mockBuild.exotic,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: t.body(fontSize: OptionCTokens.typeMono),
            ),
            const SizedBox(height: OptionCTokens.space6),
            Text('STATS', style: t.displayLabel()),
            for (final s in top)
              Padding(
                padding: const EdgeInsets.only(top: 2),
                child: _StatRow(label: s.$1, value: s.$2),
              ),
            const Spacer(),
            Row(
              children: [
                Expanded(
                  child: Text(
                    mockBuild.setName,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: t.mono(fontSize: OptionCTokens.typeTag),
                  ),
                ),
                ...List.generate(mockBuild.setPiecesMax, (i) {
                  final on = i < mockBuild.setPieces;
                  return Container(
                    width: 8,
                    height: 8,
                    margin: const EdgeInsets.only(left: 3),
                    decoration: BoxDecoration(
                      color: on ? t.success : t.surface,
                      border: Border.all(color: t.line, width: OptionCTokens.rule),
                    ),
                  );
                }),
                const SizedBox(width: 4),
                Text(
                  '${mockBuild.setPieces}/${mockBuild.setPiecesMax}',
                  style: t.mono(fontSize: OptionCTokens.typeTag),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }

  List<(String, int)> _topThree(MockBuild b) {
    final all = <(String, int)>[
      ('REC', b.recovery),
      ('DIS', b.discipline),
      ('RES', b.resilience),
      ('INT', b.intellect),
      ('STR', b.strength),
      ('MOB', b.mobility),
    ]..sort((a, c) => c.$2.compareTo(a.$2));
    return all.take(3).toList();
  }
}

class _StatRow extends StatelessWidget {
  const _StatRow({required this.label, required this.value});

  final String label;
  final int value;

  @override
  Widget build(BuildContext context) {
    final t = OptionCScope.of(context);
    final frac = (value / 100).clamp(0.0, 1.0);
    return Row(
      children: [
        SizedBox(
          width: 26,
          child: Text(label, style: t.mono(fontSize: OptionCTokens.typeTag)),
        ),
        Expanded(
          child: SizedBox(
            height: 6,
            child: Stack(
              children: [
                ColoredBox(color: t.surfaceRaised, child: const SizedBox.expand()),
                // Builds grid uses warning/gold for stat emphasis on light.
                FractionallySizedBox(
                  widthFactor: frac,
                  child: ColoredBox(color: t.warning),
                ),
              ],
            ),
          ),
        ),
        const SizedBox(width: 4),
        SizedBox(
          width: 22,
          child: Text(
            '$value',
            textAlign: TextAlign.right,
            style: t.mono(color: t.fg, fontSize: OptionCTokens.typeTag),
          ),
        ),
      ],
    );
  }
}

class _StatusTag extends StatelessWidget {
  const _StatusTag({required this.readiness});

  final String readiness;

  @override
  Widget build(BuildContext context) {
    final t = OptionCScope.of(context);
    final ok = readiness == 'Ready';
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 1),
      decoration: BoxDecoration(
        color: t.surface,
        border: Border.all(color: t.line, width: OptionCTokens.rule),
        borderRadius: BorderRadius.circular(OptionCTokens.tagPill),
      ),
      child: Text(
        readiness,
        style: TextStyle(
          fontFamily: 'Inter',
          color: ok ? t.success : t.statusWarnText,
          fontSize: OptionCTokens.typeTag,
          fontWeight: FontWeight.w600,
        ),
      ),
    );
  }
}

class _FilterChip extends StatelessWidget {
  const _FilterChip({
    required this.label,
    required this.active,
    required this.accent,
  });

  final String label;
  final bool active;
  final Color accent;

  @override
  Widget build(BuildContext context) {
    final t = OptionCScope.of(context);
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
      decoration: BoxDecoration(
        color: active ? t.selectedWash : t.surfaceRaised,
        border: Border.all(
          color: active ? accent : t.line,
          width: OptionCTokens.rule,
        ),
      ),
      child: Text(
        label,
        style: t.mono(
          color: active ? accent : t.muted,
          fontSize: OptionCTokens.typeTag,
        ),
      ),
    );
  }
}

class _BuildDetailBody extends StatelessWidget {
  const _BuildDetailBody({required this.mockBuild});

  final MockBuild mockBuild;

  @override
  Widget build(BuildContext context) {
    final t = OptionCScope.of(context);
    final prefix = t.isDark ? 'option_c_dark' : 'option_c_light';
    return ListView(
      padding: const EdgeInsets.all(OptionCTokens.space12),
      children: [
        Text(
          mockBuild.name,
          key: Key('${prefix}_detail_title'),
          style: t.title(fontSize: OptionCTokens.typeHero),
        ),
        Text(
          '${elementLabel(mockBuild.element)} · ${mockBuild.exotic} · ${mockBuild.setName}',
          style: t.mono(color: t.elementColor(mockBuild.element)),
        ),
        const SizedBox(height: OptionCTokens.space12),
        Row(
          children: [
            FilledButton.icon(
              key: Key('${prefix}_dim'),
              onPressed: () {},
              icon: const Icon(Icons.open_in_new, size: 14),
              label: const Text('Open DIM'),
              style: FilledButton.styleFrom(
                backgroundColor: t.accent,
                foregroundColor: t.onAccent,
                shape: const RoundedRectangleBorder(),
              ),
            ),
            const SizedBox(width: OptionCTokens.space8),
            Text(mockBuild.dimShareId, style: t.mono()),
          ],
        ),
        const SizedBox(height: OptionCTokens.space16),
        _FlapPanel(
          title: 'ARMOR · LOCAL OPTIMIZER',
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              for (final row in kMockArmorPool)
                Padding(
                  padding: const EdgeInsets.only(bottom: OptionCTokens.space4),
                  child: Text(row, style: t.mono(color: t.fg)),
                ),
              const SizedBox(height: OptionCTokens.space8),
              Row(
                children: [
                  OutlinedButton(
                    key: Key('${prefix}_optimize'),
                    onPressed: () {},
                    style: OutlinedButton.styleFrom(
                      foregroundColor: t.fg,
                      side: BorderSide(color: t.line, width: OptionCTokens.rule),
                      shape: const RoundedRectangleBorder(),
                    ),
                    child: const Text('Optimize'),
                  ),
                  const SizedBox(width: OptionCTokens.space6),
                  OutlinedButton(
                    onPressed: () {},
                    style: OutlinedButton.styleFrom(
                      foregroundColor: t.fg,
                      side: BorderSide(color: t.line, width: OptionCTokens.rule),
                      shape: const RoundedRectangleBorder(),
                    ),
                    child: const Text('Fill In'),
                  ),
                  const SizedBox(width: OptionCTokens.space6),
                  FilledButton(
                    key: Key('${prefix}_apply'),
                    onPressed: null,
                    style: FilledButton.styleFrom(
                      disabledBackgroundColor: t.danger.withValues(alpha: 0.35),
                      disabledForegroundColor: t.fg,
                      shape: const RoundedRectangleBorder(),
                    ),
                    child: const Text('Apply to character'),
                  ),
                ],
              ),
              const SizedBox(height: OptionCTokens.space4),
              Text(
                'Apply disabled: sign in required (visible gate — not hidden).',
                style: t.mono(color: t.danger),
              ),
            ],
          ),
        ),
        const SizedBox(height: OptionCTokens.space12),
        _FlapPanel(
          title: 'GAP REPORT',
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                'Placeholder — fixture gaps only (no live inventory).',
                style: t.mono(),
              ),
              const SizedBox(height: OptionCTokens.space6),
              _GapLine(
                label: 'Energy mods',
                detail: '2 missing · Harmonic + Font of Focus',
                ok: false,
              ),
              _GapLine(
                label: 'Armor piece',
                detail: 'Boots roll below target Recovery',
                ok: false,
              ),
              _GapLine(
                label: 'Exotic owned',
                detail: 'Dawn Chorus present in fixture pool',
                ok: true,
              ),
            ],
          ),
        ),
      ],
    );
  }
}

class _GapLine extends StatelessWidget {
  const _GapLine({
    required this.label,
    required this.detail,
    required this.ok,
  });

  final String label;
  final String detail;
  final bool ok;

  @override
  Widget build(BuildContext context) {
    final t = OptionCScope.of(context);
    return Padding(
      padding: const EdgeInsets.only(bottom: OptionCTokens.space4),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            width: 8,
            height: 8,
            margin: const EdgeInsets.only(top: 3),
            decoration: BoxDecoration(
              color: ok ? t.success : t.warning,
              border: Border.all(color: t.line, width: OptionCTokens.rule),
            ),
          ),
          const SizedBox(width: OptionCTokens.space6),
          Expanded(
            child: Text.rich(
              TextSpan(
                children: [
                  TextSpan(
                    text: '$label · ',
                    style: t.body(
                      fontSize: OptionCTokens.typeMono,
                      weight: FontWeight.w600,
                    ),
                  ),
                  TextSpan(text: detail, style: t.mono()),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _CatalogBody extends StatelessWidget {
  const _CatalogBody();

  @override
  Widget build(BuildContext context) {
    final t = OptionCScope.of(context);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Container(
          color: t.surface,
          padding: const EdgeInsets.all(OptionCTokens.space12),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text('Catalog', style: t.title(fontSize: OptionCTokens.typeBody)),
              const SizedBox(height: OptionCTokens.space6),
              Wrap(
                spacing: OptionCTokens.space6,
                children: [
                  _FilterChip(label: 'Owned', active: true, accent: t.accent),
                  _FilterChip(label: 'Energy', active: false, accent: t.accent),
                  _FilterChip(
                    label: 'Hand Cannon',
                    active: false,
                    accent: t.accent,
                  ),
                ],
              ),
            ],
          ),
        ),
        Container(height: OptionCTokens.rule, color: t.line),
        Expanded(
          child: GridView.builder(
            padding: const EdgeInsets.all(OptionCTokens.space12),
            gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
              crossAxisCount: OptionCTokens.gridColumns,
              mainAxisExtent: 110,
              mainAxisSpacing: OptionCTokens.space8,
              crossAxisSpacing: OptionCTokens.space8,
            ),
            itemCount: kMockCatalog.length,
            itemBuilder: (context, i) {
              final item = kMockCatalog[i];
              return Material(
                key: Key('option_c_catalog_${item.name}'),
                color: t.surfaceRaised,
                child: Container(
                  decoration: BoxDecoration(
                    border: Border.all(color: t.line, width: OptionCTokens.rule),
                  ),
                  padding: const EdgeInsets.all(OptionCTokens.cardPad),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(item.name, style: t.title()),
                      Text(
                        '${item.slot} · ${elementLabel(item.element)}',
                        style: t.mono(
                          color: t.elementColor(item.element),
                        ),
                      ),
                      const Spacer(),
                      _StatusTag(
                        readiness: item.owned ? 'Ready' : 'Needs armor',
                      ),
                    ],
                  ),
                ),
              );
            },
          ),
        ),
      ],
    );
  }
}

class _SettingsBody extends StatelessWidget {
  const _SettingsBody();

  @override
  Widget build(BuildContext context) {
    final t = OptionCScope.of(context);
    final prefix = t.isDark ? 'option_c_dark' : 'option_c_light';
    return ListView(
      padding: const EdgeInsets.all(OptionCTokens.space12),
      children: [
        Text('Settings', style: t.title(fontSize: OptionCTokens.typeHero)),
        const SizedBox(height: OptionCTokens.space12),
        _FlapPanel(
          title: 'BUNGIE ACCOUNT',
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                'Public + PKCE. Sign-in stays visible — never buried.',
                style: t.mono(),
              ),
              const SizedBox(height: OptionCTokens.space10),
              Row(
                children: [
                  FilledButton(
                    key: Key('${prefix}_sign_in'),
                    onPressed: () {},
                    style: FilledButton.styleFrom(
                      backgroundColor: t.accent,
                      foregroundColor: t.onAccent,
                      minimumSize: const Size(140, 40),
                      shape: const RoundedRectangleBorder(),
                    ),
                    child: const Text('Sign in to Bungie'),
                  ),
                  const SizedBox(width: OptionCTokens.space8),
                  OutlinedButton(
                    key: Key('${prefix}_sign_out'),
                    onPressed: () {},
                    style: OutlinedButton.styleFrom(
                      foregroundColor: t.danger,
                      side: BorderSide(color: t.danger, width: OptionCTokens.rule),
                      minimumSize: const Size(100, 40),
                      shape: const RoundedRectangleBorder(),
                    ),
                    child: const Text('Sign out'),
                  ),
                ],
              ),
            ],
          ),
        ),
        const SizedBox(height: OptionCTokens.space12),
        _FlapPanel(
          title: 'INVENTORY',
          child: Row(
            children: [
              OutlinedButton(
                key: Key('${prefix}_inventory_sync'),
                onPressed: () {},
                style: OutlinedButton.styleFrom(
                  foregroundColor: t.fg,
                  side: BorderSide(color: t.line, width: OptionCTokens.rule),
                  shape: const RoundedRectangleBorder(),
                ),
                child: const Text('Sync inventory'),
              ),
              const SizedBox(width: OptionCTokens.space10),
              Text('Last sync: never (fixture)', style: t.mono()),
            ],
          ),
        ),
        const SizedBox(height: OptionCTokens.space12),
        _FlapPanel(
          title: 'DIM ARMOR CSV / MATRIX PATH',
          child: Text(
            'Paths stay in Settings; no silent writes in this mockup.',
            style: t.mono(),
          ),
        ),
      ],
    );
  }
}

class _FlapPanel extends StatelessWidget {
  const _FlapPanel({required this.title, required this.child});

  final String title;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    final t = OptionCScope.of(context);
    return Container(
      decoration: BoxDecoration(
        color: t.surfaceRaised,
        border: Border.all(color: t.line, width: OptionCTokens.rule),
      ),
      padding: const EdgeInsets.all(OptionCTokens.space12),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(title, style: t.displayLabel()),
          const SizedBox(height: OptionCTokens.space8),
          child,
        ],
      ),
    );
  }
}
