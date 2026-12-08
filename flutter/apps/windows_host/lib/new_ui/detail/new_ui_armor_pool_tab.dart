import 'package:destiny2_domain/destiny2_domain.dart';
import 'package:flutter/material.dart';

import '../../optimize/builds_optimize_controller.dart';
import '../theme/new_ui_tokens.dart';
import '../widgets/new_ui_synergy_toggle.dart';

/// Armor pool + Optimize tab (mockup 03-optimize).
class NewUiArmorPoolTab extends StatelessWidget {
  const NewUiArmorPoolTab({
    super.key,
    required this.controller,
    required this.guardianClass,
    this.statTargets = const SoftStatTargets(),
    required this.onUseResult,
    required this.onCancel,
    this.setBonusKeyByItemHash = const {},
    this.setBonusPerkTitlesByKey = const {},
  });

  final BuildsOptimizeController controller;
  final GuardianClass guardianClass;
  final SoftStatTargets statTargets;
  final Future<void> Function(int index) onUseResult;
  final VoidCallback onCancel;
  final Map<int, String> setBonusKeyByItemHash;

  /// Short perk titles from existing build/catalog set-bonus text (lowercased
  /// set key → title). Empty → result cards omit the perk line.
  final Map<String, String> setBonusPerkTitlesByKey;

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: controller,
      builder: (context, _) {
        final left = Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            _OptimizePanel(controller: controller),
            const SizedBox(height: NewUiTokens.spaceMd),
            _ResultsPanel(
              controller: controller,
              statTargets: statTargets,
              onUseResult: onUseResult,
              onCancel: onCancel,
              setBonusPerkTitlesByKey: setBonusPerkTitlesByKey,
            ),
          ],
        );
        final right = _ArmorPoolSetsPanel(
          controller: controller,
          guardianClass: guardianClass,
          setBonusKeyByItemHash: setBonusKeyByItemHash,
        );
        return LayoutBuilder(
          key: const Key('new_ui_detail_armor_pool'),
          builder: (context, constraints) {
            final wide = constraints.maxWidth >= 720;
            if (wide) {
              return Padding(
                padding: const EdgeInsets.all(NewUiTokens.spaceLg),
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Expanded(flex: 3, child: SingleChildScrollView(child: left)),
                    const SizedBox(width: NewUiTokens.spaceLg),
                    Expanded(
                      flex: 2,
                      child: SingleChildScrollView(child: right),
                    ),
                  ],
                ),
              );
            }
            return ListView(
              padding: const EdgeInsets.all(NewUiTokens.spaceLg),
              children: [
                left,
                const SizedBox(height: NewUiTokens.spaceMd),
                right,
              ],
            );
          },
        );
      },
    );
  }
}

class _OptimizePanel extends StatelessWidget {
  const _OptimizePanel({required this.controller});

  final BuildsOptimizeController controller;

  @override
  Widget build(BuildContext context) {
    final tokens = NewUiTokens.of(context);
    final disabled = controller.disabledReason;
    final noCsv = controller.armorItems.isEmpty || disabled != null;

    return _Panel(
      title: 'OPTIMIZE',
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          if (noCsv)
            Text(
              disabled ??
                  'No DIM Armor CSV imported. Import in Settings to enable '
                  'Optimize.',
              style: TextStyle(color: tokens.muted, fontSize: 11),
            )
          else ...[
            Row(
              children: [
                Expanded(
                  child: Text(
                    'Rank by synergy',
                    style: TextStyle(color: tokens.foreground, fontSize: 11.5),
                  ),
                ),
                NewUiSynergyToggle(
                  key: const Key('new_ui_optimize_synergy'),
                  on: controller.rankBySynergy,
                  onPressed: () => controller.setRankBySynergy(
                    !controller.rankBySynergy,
                  ),
                  onLabel: 'On',
                  offLabel: 'Off',
                ),
              ],
            ),
            Text(
              controller.synergyUnavailableNote ??
                  controller.synergySetReason ??
                  (controller.rankBySynergy
                      ? 'Chooses the sets first, then the stats that fit '
                          'the loop. On for this session.'
                      : 'Chooses the sets first, then the stats that fit '
                          'the loop. Off: ranks by stat priorities only.'),
              style: TextStyle(color: tokens.muted, fontSize: 10),
            ),
            if (controller.rankBySynergy) ...[
              const SizedBox(height: NewUiTokens.spaceSm),
              TextField(
                decoration: const InputDecoration(
                  labelText: 'Keyword / verb (optional)',
                  isDense: true,
                  border: OutlineInputBorder(),
                ),
                onChanged: controller.setSynergyKeyword,
              ),
            ],
          ],
        ],
      ),
    );
  }
}

class _ResultsPanel extends StatelessWidget {
  const _ResultsPanel({
    required this.controller,
    required this.statTargets,
    required this.onUseResult,
    required this.onCancel,
    this.setBonusPerkTitlesByKey = const {},
  });

  final BuildsOptimizeController controller;
  final SoftStatTargets statTargets;
  final Future<void> Function(int index) onUseResult;
  final VoidCallback onCancel;
  final Map<String, String> setBonusPerkTitlesByKey;

  @override
  Widget build(BuildContext context) {
    final tokens = NewUiTokens.of(context);
    final combos = controller.combinations;
    if (combos.isEmpty) {
      return _Panel(
        key: const Key('new_ui_optimize_results'),
        title: 'RESULTS',
        child: Text(
          controller.running
              ? 'Finding kits…'
              : 'No optimize results yet. Run Optimize from the header.',
          style: TextStyle(color: tokens.muted, fontSize: 11.5),
        ),
      );
    }

    final selected = controller.selectedIndex.clamp(0, combos.length - 1);

    return _Panel(
      key: const Key('new_ui_optimize_results'),
      title: 'RESULTS',
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(
            '${combos.length} combination${combos.length == 1 ? '' : 's'} '
            'from your armor pool',
            style: TextStyle(color: tokens.muted, fontSize: 10.5),
          ),
          const SizedBox(height: NewUiTokens.spaceSm),
          for (var i = 0; i < combos.length; i++)
            Padding(
              padding: const EdgeInsets.only(bottom: NewUiTokens.spaceSm),
              child: _ResultCard(
                index: i,
                combo: combos[i],
                selected: i == selected,
                statTargets: statTargets,
                onSelect: () => controller.selectResult(i),
                perkLine: _perkLineForCombo(
                  combos[i],
                  setBonusPerkTitlesByKey,
                ),
              ),
            ),
          Row(
            children: [
              Material(
                color: Colors.transparent,
                child: InkWell(
                  key: const Key('new_ui_optimize_cancel'),
                  onTap: onCancel,
                  child: Padding(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 8,
                      vertical: 6,
                    ),
                    child: Text(
                      'Cancel',
                      style: TextStyle(color: tokens.muted, fontSize: 11),
                    ),
                  ),
                ),
              ),
              const Spacer(),
              Material(
                color: tokens.signal,
                child: InkWell(
                  key: const Key('new_ui_optimize_use_result'),
                  onTap: controller.applying
                      ? null
                      : () => onUseResult(selected),
                  child: Padding(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 12,
                      vertical: 8,
                    ),
                    child: Text(
                      'Use this result',
                      style: TextStyle(
                        color: tokens.panelRaised,
                        fontSize: 11,
                        fontWeight: FontWeight.w500,
                      ),
                    ),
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

class _ResultCard extends StatelessWidget {
  const _ResultCard({
    required this.index,
    required this.combo,
    required this.selected,
    required this.statTargets,
    required this.onSelect,
    this.perkLine = '',
  });

  final int index;
  final ArmorCombination combo;
  final bool selected;
  final SoftStatTargets statTargets;
  final VoidCallback onSelect;
  final String perkLine;

  @override
  Widget build(BuildContext context) {
    final tokens = NewUiTokens.of(context);
    final rank = index == 0 ? '#1 Best' : '#${index + 1}';
    final setBox = formatCombinationSetBonusBox(combo);
    final borderColor = selected ? tokens.signal : tokens.hairline;

    return Material(
      color: tokens.panel,
      child: InkWell(
        onTap: onSelect,
        child: Container(
          padding: const EdgeInsets.all(NewUiTokens.spaceMd),
          decoration: BoxDecoration(
            border: Border.all(color: borderColor, width: selected ? 1.5 : 1),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Row(
                children: [
                  Text(
                    rank,
                    style: TextStyle(
                      color: tokens.muted,
                      fontSize: 10,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                  const SizedBox(width: NewUiTokens.spaceSm),
                  Expanded(
                    child: Text(
                      setBox,
                      style: TextStyle(
                        color: tokens.foreground,
                        fontSize: 12,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ),
                  if (selected)
                    Text(
                      'Selected',
                      style: TextStyle(
                        color: tokens.signal,
                        fontSize: 10.5,
                        fontWeight: FontWeight.w500,
                      ),
                    ),
                ],
              ),
              if (perkLine.trim().isNotEmpty) ...[
                const SizedBox(height: 2),
                Text(
                  perkLine.trim(),
                  style: TextStyle(color: tokens.muted, fontSize: 10.5),
                ),
              ],
              const SizedBox(height: NewUiTokens.spaceSm),
              _CompactStatStrip(combo: combo, statTargets: statTargets),
            ],
          ),
        ),
      ),
    );
  }
}

String _perkLineForCombo(
  ArmorCombination combo,
  Map<String, String> titlesByKey,
) {
  if (titlesByKey.isEmpty || combo.setBonusSummary.isEmpty) return '';
  final parts = <String>[];
  for (final e in combo.setBonusSummary) {
    final key = e.setBonusKey.trim().toLowerCase();
    if (key.isEmpty) continue;
    final title = (titlesByKey[key] ?? '').trim();
    if (title.isEmpty) continue;
    if (!parts.contains(title)) parts.add(title);
  }
  return parts.join(' + ');
}

/// Mockup 03-optimize: six abbreviated 0–200 bars in one row.
class _CompactStatStrip extends StatelessWidget {
  const _CompactStatStrip({required this.combo, required this.statTargets});

  final ArmorCombination combo;
  final SoftStatTargets statTargets;

  static const _abbrev = <ArmorStatName, String>{
    ArmorStatName.health: 'HER',
    ArmorStatName.melee: 'MEL',
    ArmorStatName.grenade: 'GRE',
    ArmorStatName.superStat: 'SUP',
    ArmorStatName.classStat: 'CLA',
    ArmorStatName.weapons: 'WEA',
  };

  @override
  Widget build(BuildContext context) {
    final tokens = NewUiTokens.of(context);
    return Row(
      children: [
        for (final s in ArmorStatName.all) ...[
          Expanded(
            child: _MiniStatCell(
              label: _abbrev[s] ?? s.wireName,
              value: combo.estimatedStats[s] ?? 0,
              target: statTargets[s],
              highlight: selectedTarget(s),
              tokens: tokens,
            ),
          ),
        ],
      ],
    );
  }

  bool selectedTarget(ArmorStatName s) {
    final t = statTargets[s];
    if (t == null) return false;
    return (combo.estimatedStats[s] ?? 0) >= t;
  }
}

class _MiniStatCell extends StatelessWidget {
  const _MiniStatCell({
    required this.label,
    required this.value,
    required this.target,
    required this.highlight,
    required this.tokens,
  });

  final String label;
  final int value;
  final int? target;
  final bool highlight;
  final NewUiTokens tokens;

  @override
  Widget build(BuildContext context) {
    final clamped = value.clamp(0, 200);
    final frac = clamped / 200.0;
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 2),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(
            label,
            textAlign: TextAlign.center,
            style: TextStyle(
              color: tokens.muted,
              fontSize: 8,
              fontWeight: FontWeight.w700,
            ),
          ),
          Text(
            '$clamped',
            textAlign: TextAlign.center,
            style: TextStyle(
              color: highlight ? tokens.signal : tokens.foreground,
              fontSize: 11,
              fontWeight: FontWeight.w600,
            ),
          ),
          const SizedBox(height: 2),
          SizedBox(
            height: 4,
            child: Stack(
              children: [
                Container(color: tokens.hairline),
                FractionallySizedBox(
                  widthFactor: frac,
                  child: Container(
                    color: highlight ? tokens.signal : tokens.foreground,
                  ),
                ),
                if (target != null)
                  Align(
                    alignment: Alignment(
                      ((target!.clamp(0, 200) / 200.0) * 2) - 1,
                      0,
                    ),
                    child: Container(width: 1, color: tokens.signal),
                  ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _ArmorPoolSetsPanel extends StatelessWidget {
  const _ArmorPoolSetsPanel({
    required this.controller,
    required this.guardianClass,
    required this.setBonusKeyByItemHash,
  });

  final BuildsOptimizeController controller;
  final GuardianClass guardianClass;
  final Map<int, String> setBonusKeyByItemHash;

  @override
  Widget build(BuildContext context) {
    final tokens = NewUiTokens.of(context);
    if (controller.armorItems.isEmpty) {
      return _Panel(
        key: const Key('new_ui_armor_pool_sets'),
        title: 'ARMOR POOL',
        child: Text(
          'From your DIM Armor CSV. Import in Settings to list set counts.',
          style: TextStyle(color: tokens.muted, fontSize: 11),
        ),
      );
    }

    final rows = _aggregateSetCounts(
      items: controller.armorItems,
      setBonusKeyByItemHash: setBonusKeyByItemHash,
    );
    final coverage = controller.coverageForClass(guardianClass);

    return _Panel(
      key: const Key('new_ui_armor_pool_sets'),
      title: 'ARMOR POOL',
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(
            'From your DIM Armor CSV',
            style: TextStyle(color: tokens.muted, fontSize: 10.5),
          ),
          if (coverage != null) ...[
            const SizedBox(height: NewUiTokens.spaceXs),
            Text(
              '${coverage.slotGoalsMet} of ${coverage.slotGoalsTotal} slot '
              'goals met · ${coverage.setUniverseCount} sets in universe',
              style: TextStyle(color: tokens.muted, fontSize: 10.5),
            ),
          ],
          const SizedBox(height: NewUiTokens.spaceSm),
          if (rows.isEmpty)
            Text(
              'No legendary set keys resolved from armor CSV.',
              style: TextStyle(color: tokens.muted, fontSize: 11),
            )
          else
            Table(
              columnWidths: const {
                0: FlexColumnWidth(2),
                1: FlexColumnWidth(1),
              },
              children: [
                TableRow(
                  children: [
                    _head(context, 'SET'),
                    _head(context, 'PIECES OWNED'),
                  ],
                ),
                for (final row in rows)
                  TableRow(
                    children: [
                      Padding(
                        padding: const EdgeInsets.symmetric(vertical: 3),
                        child: Text(
                          row.setKey,
                          style: TextStyle(
                            color: tokens.foreground,
                            fontSize: 11,
                          ),
                        ),
                      ),
                      Text(
                        '${row.pieceCount}',
                        style: TextStyle(
                          color: tokens.foreground,
                          fontSize: 11,
                        ),
                      ),
                    ],
                  ),
              ],
            ),
          const SizedBox(height: NewUiTokens.spaceSm),
          Text(
            'Aggregate counts only. No item rows are stored in this app\'s '
            'shared files.',
            style: TextStyle(color: tokens.muted, fontSize: 9.5, height: 1.2),
          ),
        ],
      ),
    );
  }

  Widget _head(BuildContext context, String text) {
    return Padding(
      padding: const EdgeInsets.only(bottom: NewUiTokens.spaceXs),
      child: Text(
        text,
        style: TextStyle(
          color: NewUiTokens.of(context).muted,
          fontSize: 10,
          fontWeight: FontWeight.w700,
          letterSpacing: 0.5,
        ),
      ),
    );
  }
}

class _SetCountRow {
  const _SetCountRow({required this.setKey, required this.pieceCount});
  final String setKey;
  final int pieceCount;
}

List<_SetCountRow> _aggregateSetCounts({
  required List<FillInInventoryItem> items,
  required Map<int, String> setBonusKeyByItemHash,
}) {
  final counts = <String, int>{};
  for (final item in items) {
    final key = armorPoolSetKeyForItem(
      item,
      setKeyByItemHash: setBonusKeyByItemHash,
    );
    if (key == null || key.trim().isEmpty) continue;
    counts[key] = (counts[key] ?? 0) + 1;
  }
  final keys = counts.keys.toList()..sort();
  return [
    for (final k in keys) _SetCountRow(setKey: k, pieceCount: counts[k]!),
  ];
}

class _Panel extends StatelessWidget {
  const _Panel({
    super.key,
    required this.title,
    required this.child,
  });

  final String title;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    final tokens = NewUiTokens.of(context);
    return Container(
      padding: const EdgeInsets.all(NewUiTokens.spaceMd),
      decoration: BoxDecoration(
        color: tokens.panelRaised,
        border: Border.all(color: tokens.hairline),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(
            title,
            style: TextStyle(
              color: tokens.foreground,
              fontSize: 10,
              fontWeight: FontWeight.w700,
              letterSpacing: 0.6,
            ),
          ),
          const SizedBox(height: NewUiTokens.spaceSm),
          child,
        ],
      ),
    );
  }
}