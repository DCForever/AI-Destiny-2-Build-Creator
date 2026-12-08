import 'package:destiny2_domain/destiny2_domain.dart';
import 'package:flutter/material.dart';

import '../../optimize/builds_optimize_apply.dart';
import '../../optimize/builds_optimize_controller.dart';
import '../theme/new_ui_tokens.dart';
import '../widgets/stat_bar_200.dart';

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
  });

  final BuildsOptimizeController controller;
  final GuardianClass guardianClass;
  final SoftStatTargets statTargets;
  final Future<void> Function(int index) onUseResult;
  final VoidCallback onCancel;
  final Map<int, String> setBonusKeyByItemHash;

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: controller,
      builder: (context, _) {
        return ListView(
          key: const Key('new_ui_detail_armor_pool'),
          padding: const EdgeInsets.all(NewUiTokens.spaceLg),
          children: [
            _OptimizePanel(controller: controller),
            const SizedBox(height: NewUiTokens.spaceMd),
            _ResultsPanel(
              controller: controller,
              statTargets: statTargets,
              onUseResult: onUseResult,
              onCancel: onCancel,
            ),
            const SizedBox(height: NewUiTokens.spaceMd),
            _ArmorPoolSetsPanel(
              controller: controller,
              guardianClass: guardianClass,
              setBonusKeyByItemHash: setBonusKeyByItemHash,
            ),
          ],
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
                Switch(
                  key: const Key('new_ui_optimize_synergy'),
                  value: controller.rankBySynergy,
                  onChanged: controller.setRankBySynergy,
                ),
              ],
            ),
            Text(
              controller.synergyUnavailableNote ??
                  controller.synergySetReason ??
                  'Session only — default off; set-first fill-in',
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
  });

  final BuildsOptimizeController controller;
  final SoftStatTargets statTargets;
  final Future<void> Function(int index) onUseResult;
  final VoidCallback onCancel;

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
          for (var i = 0; i < combos.length; i++)
            Padding(
              padding: const EdgeInsets.only(bottom: NewUiTokens.spaceSm),
              child: _ResultCard(
                index: i,
                combo: combos[i],
                selected: i == selected,
                statTargets: statTargets,
                onSelect: () => controller.selectResult(i),
                onUse: controller.applying
                    ? null
                    : () => onUseResult(i),
              ),
            ),
          Row(
            children: [
              TextButton(
                key: const Key('new_ui_optimize_cancel'),
                onPressed: onCancel,
                child: const Text('Cancel'),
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
    this.onUse,
  });

  final int index;
  final ArmorCombination combo;
  final bool selected;
  final SoftStatTargets statTargets;
  final VoidCallback onSelect;
  final VoidCallback? onUse;

  @override
  Widget build(BuildContext context) {
    final tokens = NewUiTokens.of(context);
    final title = index == 0 ? '#1 Best' : '#${index + 1}';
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
                    title,
                    style: TextStyle(
                      color: tokens.foreground,
                      fontSize: 12,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                  const Spacer(),
                  Text(
                    'score ${combo.score}',
                    style: TextStyle(color: tokens.muted, fontSize: 10.5),
                  ),
                ],
              ),
              const SizedBox(height: NewUiTokens.spaceXs),
              Text(
                setBox,
                style: TextStyle(color: tokens.muted, fontSize: 10.5),
              ),
              const SizedBox(height: NewUiTokens.spaceSm),
              _StatStrip(combo: combo, statTargets: statTargets),
              if (selected && onUse != null) ...[
                const SizedBox(height: NewUiTokens.spaceSm),
                Align(
                  alignment: Alignment.centerLeft,
                  child: FilledButton(
                    key: const Key('new_ui_optimize_use_result'),
                    onPressed: onUse,
                    child: const Text('Use this result'),
                  ),
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }
}

class _StatStrip extends StatelessWidget {
  const _StatStrip({required this.combo, required this.statTargets});

  final ArmorCombination combo;
  final SoftStatTargets statTargets;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        for (final s in ArmorStatName.all)
          StatBar200(
            label: s.wireName,
            value: combo.estimatedStats[s] ?? 0,
            target: _mockTarget(s),
            statId: mockStatIdFromArmorStat(s),
          ),
      ],
    );
  }

  int? _mockTarget(ArmorStatName s) {
    final domainTarget = statTargets[s];
    if (domainTarget == null) return null;
    return domainTarget;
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
      return const SizedBox.shrink();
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
          if (coverage != null)
            Text(
              '${coverage.slotGoalsMet} of ${coverage.slotGoalsTotal} slot goals '
              'met · ${coverage.setUniverseCount} sets in universe',
              style: TextStyle(color: tokens.muted, fontSize: 10.5),
            ),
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
            'Aggregate counts across your imported DIM armor CSV — not '
            'per-build slot assignments.',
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