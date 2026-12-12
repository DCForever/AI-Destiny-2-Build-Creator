import 'package:destiny2_domain/destiny2_domain.dart';
import 'package:flutter/material.dart';

import '../../builds_mock/builds_mock_models.dart';
import '../../optimize/builds_optimize_apply.dart';
import '../theme/new_ui_tokens.dart';
import '../widgets/stat_bar_200.dart';
import 'new_ui_equipment_slot_label.dart';
import 'new_ui_stats_panel.dart';

/// Display labels for armor slots (same as best-owned table / mockup).
String gapEquipmentSlotLabel(EquipmentSlot slot) =>
    newUiEquipmentSlotLabel(slot);

/// Gap report detail tab (mockup 06-gap): ideal vs owned shortfall.
class NewUiGapReportTab extends StatelessWidget {
  const NewUiGapReportTab({
    super.key,
    this.report,
    this.stats,
    this.targets = const {},
    this.onFindInCatalog,
    this.onOpenWeapons,
  });

  final BuildGapReport? report;
  final List<MockStatTotal>? stats;

  /// Soft targets for [NewUiStatsPanel] / stat bars when [stats] omitted.
  final Map<MockStatId, int> targets;
  final void Function(String setBonusKey)? onFindInCatalog;
  final VoidCallback? onOpenWeapons;

  @override
  Widget build(BuildContext context) {
    final r = report;
    if (r == null || !r.hasGaps) {
      return Center(
        key: const Key('new_ui_detail_gap_empty'),
        child: Text(
          'No gaps for this build.',
          textAlign: TextAlign.center,
          style: TextStyle(
            color: NewUiTokens.of(context).muted,
            fontSize: 12,
          ),
        ),
      );
    }

    return LayoutBuilder(
      builder: (context, viewportConstraints) {
        final content = LayoutBuilder(
          builder: (context, constraints) {
            final wide = constraints.maxWidth >= 880;
            final left = Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                _IdealPanel(report: r),
                const SizedBox(height: NewUiTokens.spaceMd),
                _MissingPanel(
                  report: r,
                  onFindInCatalog: onFindInCatalog,
                  onOpenWeapons: onOpenWeapons,
                ),
              ],
            );
            final right = _BestOwnedPanel(
              report: r,
              stats: stats,
              targets: targets,
            );
            if (wide) {
              return Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Expanded(child: left),
                  const SizedBox(width: NewUiTokens.spaceLg),
                  Expanded(child: right),
                ],
              );
            }
            return Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                left,
                const SizedBox(height: NewUiTokens.spaceMd),
                right,
              ],
            );
          },
        );
        if (viewportConstraints.maxHeight >= 600) {
          return Padding(
            key: const Key('new_ui_detail_gap'),
            padding: const EdgeInsets.all(NewUiTokens.spaceLg),
            child: content,
          );
        }
        return SingleChildScrollView(
          key: const Key('new_ui_detail_gap'),
          padding: const EdgeInsets.all(NewUiTokens.spaceLg),
          child: content,
        );
      },
    );
  }
}

class _IdealPanel extends StatelessWidget {
  const _IdealPanel({required this.report});

  final BuildGapReport report;

  @override
  Widget build(BuildContext context) {
    final tokens = NewUiTokens.of(context);
    final ideal = report.ideal;
    final gapCount = report.gaps.length;
    final rows = <_IdealRow>[];

    final exoName = (ideal.lockedExoticName ?? '').trim();
    if (exoName.isNotEmpty || ideal.lockedExoticItemHash != null) {
      final label = exoName.isNotEmpty
          ? 'Exotic · $exoName'
          : 'Exotic · hash:${ideal.lockedExoticItemHash}';
      final met = !_hasGapKind(BuildGapKind.missingExotic);
      rows.add(
        _IdealRow(
          label: label,
          detail: met ? 'Owned' : 'Missing from inventory',
          met: met,
        ),
      );
    }
    for (final g in ideal.setBonusGoals) {
      final key = g.setBonusKey.trim();
      if (key.isEmpty) continue;
      final gap = _setGap(key);
      final met = gap == null;
      final owned =
          met ? g.minPieces : gap.ownedSlots.length.clamp(0, g.minPieces);
      rows.add(
        _IdealRow(
          label: '${g.minPieces}pc $key',
          detail: '$owned of ${g.minPieces} pieces owned',
          met: met,
        ),
      );
    }
    for (final e in ideal.statTargets.entries) {
      final gap = _statGap(e.key);
      final met = gap == null;
      final best = gap?.bestReachable;
      final detail = met
          ? 'Best kit reaches ${e.value}'
          : (best == null
              ? 'Short of ${e.value}'
              : 'Best kit reaches $best · short by ${e.value - best}');
      rows.add(
        _IdealRow(
          label: '${e.key.wireName} ${e.value}',
          detail: detail,
          met: met,
        ),
      );
    }

    return _RaisedSection(
      key: const Key('new_ui_gap_ideal'),
      title: 'IDEAL SET WOULD NEED',
      badge: '$gapCount gap${gapCount == 1 ? '' : 's'}',
      child: rows.isEmpty
          ? Text(
              'No hard armor requirements.',
              style: TextStyle(color: tokens.muted, fontSize: 11.5),
            )
          : Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                for (var i = 0; i < rows.length; i++)
                  Padding(
                    padding: const EdgeInsets.only(bottom: NewUiTokens.spaceXs),
                    child: _IdealRowLine(row: rows[i]),
                  ),
              ],
            ),
    );
  }

  bool _hasGapKind(BuildGapKind kind) => report.gaps.any((g) => g.kind == kind);

  BuildGap? _setGap(String setBonusKey) {
    for (final g in report.gaps) {
      if (g.kind == BuildGapKind.missingSetPieces &&
          (g.setBonusKey ?? '').trim() == setBonusKey.trim()) {
        return g;
      }
    }
    return null;
  }

  BuildGap? _statGap(ArmorStatName stat) {
    for (final g in report.gaps) {
      if (g.kind == BuildGapKind.statShortfall && g.stat == stat) return g;
    }
    return null;
  }
}

class _IdealRow {
  const _IdealRow({
    required this.label,
    required this.detail,
    required this.met,
  });
  final String label;
  final String detail;
  final bool met;
}

class _IdealRowLine extends StatelessWidget {
  const _IdealRowLine({required this.row});
  final _IdealRow row;

  @override
  Widget build(BuildContext context) {
    final tokens = NewUiTokens.of(context);
    final statusColor = row.met ? tokens.signal : tokens.tier100Plus;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Expanded(
              child: Text(
                row.label,
                style: TextStyle(
                  color: tokens.foreground,
                  fontSize: 11.5,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ),
            Text(
              row.met ? 'Met' : 'Missing',
              style: TextStyle(
                color: statusColor,
                fontSize: 10,
                fontWeight: FontWeight.w700,
              ),
            ),
          ],
        ),
        if (row.detail.trim().isNotEmpty) ...[
          const SizedBox(height: 2),
          Text(
            row.detail,
            style: TextStyle(color: tokens.muted, fontSize: 10.5, height: 1.25),
          ),
        ],
      ],
    );
  }
}

class _MissingPanel extends StatelessWidget {
  const _MissingPanel({
    required this.report,
    this.onFindInCatalog,
    this.onOpenWeapons,
  });

  final BuildGapReport report;
  final void Function(String setBonusKey)? onFindInCatalog;
  final VoidCallback? onOpenWeapons;

  @override
  Widget build(BuildContext context) {
    final tokens = NewUiTokens.of(context);
    return _RaisedSection(
      key: const Key('new_ui_gap_missing'),
      title: 'MISSING OR SHORT',
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          for (var i = 0; i < report.gaps.length; i++)
            Padding(
              padding: const EdgeInsets.only(bottom: NewUiTokens.spaceSm),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    _gapTitle(report.gaps[i]),
                    key: Key('new_ui_gap_missing_$i'),
                    style: TextStyle(
                      color: tokens.foreground,
                      fontSize: 11.5,
                      fontWeight: FontWeight.w600,
                      height: 1.25,
                    ),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    _gapDetail(report.gaps[i]),
                    style: TextStyle(
                      color: tokens.muted,
                      fontSize: 10.5,
                      height: 1.25,
                    ),
                  ),
                  _GapActions(
                    gap: report.gaps[i],
                    onFindInCatalog: onFindInCatalog,
                    onOpenWeapons: onOpenWeapons,
                  ),
                ],
              ),
            ),
        ],
      ),
    );
  }
}

class _GapActions extends StatelessWidget {
  const _GapActions({
    required this.gap,
    this.onFindInCatalog,
    this.onOpenWeapons,
  });

  final BuildGap gap;
  final void Function(String setBonusKey)? onFindInCatalog;
  final VoidCallback? onOpenWeapons;

  @override
  Widget build(BuildContext context) {
    final tokens = NewUiTokens.of(context);
    if (gap.kind == BuildGapKind.missingSetPieces &&
        onFindInCatalog != null &&
        (gap.setBonusKey ?? '').trim().isNotEmpty) {
      return Material(
        color: Colors.transparent,
        child: InkWell(
          key: Key('new_ui_gap_find_catalog_${gap.setBonusKey}'),
          onTap: () => onFindInCatalog!(gap.setBonusKey!.trim()),
          child: Padding(
            padding: const EdgeInsets.only(top: 4),
            child: Text(
              'Find in Catalog →',
              style: TextStyle(color: tokens.signal, fontSize: 10.5),
            ),
          ),
        ),
      );
    }
    if (gap.kind == BuildGapKind.statShortfall && onOpenWeapons != null) {
      return Material(
        color: Colors.transparent,
        child: InkWell(
          key: const Key('new_ui_gap_open_weapons'),
          onTap: onOpenWeapons,
          child: Padding(
            padding: const EdgeInsets.only(top: 4),
            child: Text(
              'Weapons',
              style: TextStyle(color: tokens.signal, fontSize: 10.5),
            ),
          ),
        ),
      );
    }
    return const SizedBox.shrink();
  }
}

String _gapTitle(BuildGap gap) {
  switch (gap.kind) {
    case BuildGapKind.missingSetPieces:
      final key = (gap.setBonusKey ?? '').trim();
      final missing = gap.missingSlots.length;
      if (key.isEmpty) return 'Missing set pieces';
      if (missing == 1) return '$key · one more piece';
      if (missing > 1) return '$key · $missing more pieces';
      return '$key · incomplete';
    case BuildGapKind.statShortfall:
      final short = (gap.targetValue ?? 0) - (gap.bestReachable ?? 0);
      final name = gap.stat?.wireName ?? 'Stat';
      if (short > 0) return '$name short by $short';
      return '$name short of target';
    case BuildGapKind.missingExotic:
      final name = (gap.exoticName ?? '').trim();
      return name.isEmpty ? 'Missing exotic' : 'Exotic · $name';
  }
}

/// Readable detail from typed gap fields (not the raw summary dump).
String _gapDetail(BuildGap gap) {
  switch (gap.kind) {
    case BuildGapKind.missingSetPieces:
      final needed = gap.minPieces ?? 0;
      final owned = gap.ownedSlots.length;
      final missing = [
        for (final s in gap.missingSlots) gapEquipmentSlotLabel(s),
      ].join(', ');
      final base = needed > 0
          ? 'You own $owned of the $needed pieces needed'
          : 'Missing set pieces';
      if (missing.isEmpty) return base;
      return '$base; missing $missing';
    case BuildGapKind.statShortfall:
      final target = gap.targetValue;
      final best = gap.bestReachable;
      if (target != null && best != null) {
        return 'Best owned kit totals $best against a target of $target';
      }
      if (target != null) return 'Short of target $target';
      return 'Short of target';
    case BuildGapKind.missingExotic:
      final name = (gap.exoticName ?? '').trim();
      return name.isEmpty ? 'Exotic not owned' : '$name not owned';
  }
}

class _BestOwnedPanel extends StatelessWidget {
  const _BestOwnedPanel({
    required this.report,
    this.stats,
    this.targets = const {},
  });

  final BuildGapReport report;
  final List<MockStatTotal>? stats;
  final Map<MockStatId, int> targets;

  @override
  Widget build(BuildContext context) {
    final tokens = NewUiTokens.of(context);
    final best = report.bestOwned;
    final combo = best?.combination;

    return _RaisedSection(
      key: const Key('new_ui_gap_best'),
      title: 'YOUR BEST FROM OWNED INVENTORY',
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          if (combo != null && combo.pieces.isNotEmpty) ...[
            _SlotPieceTable(pieces: combo.pieces),
          ] else ...[
            Text(
              best?.note?.trim().isNotEmpty == true
                  ? best!.note!.trim()
                  : 'No complete kit from owned inventory.',
              style: TextStyle(color: tokens.muted, fontSize: 11.5),
            ),
          ],
          const SizedBox(height: NewUiTokens.spaceMd),
          if (stats != null && stats!.isNotEmpty)
            NewUiStatsPanel(stats: stats!, targets: targets)
          else
            _EstimatedStatsBars(
              estimated: best?.estimatedStats ?? const {},
              targets: targets,
            ),
        ],
      ),
    );
  }
}

class _SlotPieceTable extends StatelessWidget {
  const _SlotPieceTable({required this.pieces});

  final List<ArmorOptimizePiece> pieces;

  @override
  Widget build(BuildContext context) {
    final tokens = NewUiTokens.of(context);
    return Table(
      columnWidths: const {
        0: FlexColumnWidth(0.9),
        1: FlexColumnWidth(2),
      },
      children: [
        TableRow(
          children: [
            _tableHead(context, 'SLOT'),
            _tableHead(context, 'PIECE'),
          ],
        ),
        for (final p in pieces)
          TableRow(
            children: [
              Padding(
                padding: const EdgeInsets.symmetric(vertical: 3),
                child: Text(
                  gapEquipmentSlotLabel(p.slot),
                  style: TextStyle(color: tokens.muted, fontSize: 10.5),
                ),
              ),
              Padding(
                padding: const EdgeInsets.symmetric(vertical: 3),
                child: Text(
                  _pieceLabel(p),
                  style: TextStyle(color: tokens.foreground, fontSize: 11.5),
                ),
              ),
            ],
          ),
      ],
    );
  }

  Widget _tableHead(BuildContext context, String text) {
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

  String _pieceLabel(ArmorOptimizePiece p) {
    final name = (p.itemName ?? '').trim();
    if (name.isNotEmpty) return name;
    return 'hash:${p.itemHash}';
  }
}

class _EstimatedStatsBars extends StatelessWidget {
  const _EstimatedStatsBars({
    required this.estimated,
    required this.targets,
  });

  final Map<ArmorStatName, int> estimated;
  final Map<MockStatId, int> targets;

  @override
  Widget build(BuildContext context) {
    if (estimated.isEmpty) {
      return Text(
        'No estimated stats from owned inventory.',
        style: TextStyle(
          color: NewUiTokens.of(context).muted,
          fontSize: 11,
        ),
      );
    }
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        for (final armorStat in ArmorStatName.all)
          if (estimated.containsKey(armorStat)) ...[
            Builder(
              builder: (context) {
                final mockId = mockStatIdFromArmorStat(armorStat);
                if (mockId == null) return const SizedBox.shrink();
                return StatBar200(
                  label: mockStatLabel(mockId),
                  value: estimated[armorStat] ?? 0,
                  target: targets[mockId],
                  statId: mockId,
                );
              },
            ),
          ],
      ],
    );
  }
}

class _RaisedSection extends StatelessWidget {
  const _RaisedSection({
    super.key,
    required this.title,
    required this.child,
    this.badge,
  });

  final String title;
  final String? badge;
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
          Row(
            children: [
              Expanded(
                child: Text(
                  title,
                  style: TextStyle(
                    color: tokens.foreground,
                    fontSize: 10,
                    fontWeight: FontWeight.w700,
                    letterSpacing: 0.6,
                  ),
                ),
              ),
              if ((badge ?? '').trim().isNotEmpty)
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 6,
                    vertical: 2,
                  ),
                  decoration: BoxDecoration(
                    border: Border.all(color: tokens.hairlineStrong),
                  ),
                  child: Text(
                    badge!.trim(),
                    style: TextStyle(
                      color: tokens.tier100Plus,
                      fontSize: 10,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ),
            ],
          ),
          const SizedBox(height: NewUiTokens.spaceSm),
          child,
        ],
      ),
    );
  }
}
