import 'package:destiny2_domain/destiny2_domain.dart';
import 'package:destiny2_ui_flutter/destiny2_ui_flutter.dart';
import 'package:flutter/material.dart';

/// Build-detail "Gap report" section (DBD-38).
///
/// Shown only when [report] has gaps. Hosts may inject fixture reports; live
/// inventory analysis stays in the domain / benchmark path.
class BuildsGapReportSection extends StatelessWidget {
  const BuildsGapReportSection({
    super.key,
    required this.report,
  });

  final BuildGapReport report;

  @override
  Widget build(BuildContext context) {
    if (!report.hasGaps) return const SizedBox.shrink();
    final palette = FlapPalette.of(context);
    final ideal = report.ideal;
    final best = report.bestOwned;

    return Card(
      key: const Key('builds_gap_report_section'),
      child: Padding(
        padding: const EdgeInsets.all(12),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(
              'Gap report',
              key: const Key('builds_gap_report_title'),
              style: neonMono(color: palette.foreground, fontSize: 13),
            ),
            const SizedBox(height: 6),
            Text(
              'Ideal set would need: ${_idealLine(ideal)}',
              key: const Key('builds_gap_report_ideal'),
              style: neonMono(color: palette.muted, fontSize: 11),
            ),
            const SizedBox(height: 8),
            Text(
              'Missing / short',
              style: neonMono(color: palette.foreground, fontSize: 12),
            ),
            const SizedBox(height: 4),
            for (var i = 0; i < report.gaps.length; i++)
              Padding(
                padding: const EdgeInsets.only(bottom: 4),
                child: Text(
                  '• ${report.gaps[i].summary}',
                  key: Key('builds_gap_report_gap_$i'),
                  style: neonMono(color: palette.muted, fontSize: 11),
                ),
              ),
            if (best != null) ...[
              const SizedBox(height: 8),
              Text(
                'Your best from owned inventory',
                key: const Key('builds_gap_report_best_title'),
                style: neonMono(color: palette.foreground, fontSize: 12),
              ),
              const SizedBox(height: 4),
              Text(
                _bestLine(best),
                key: const Key('builds_gap_report_best'),
                style: neonMono(color: palette.muted, fontSize: 11),
              ),
            ],
          ],
        ),
      ),
    );
  }
}

String _idealLine(BuildGapIdealRequirements ideal) {
  final parts = <String>[];
  final exo = (ideal.lockedExoticName ?? '').trim();
  if (exo.isNotEmpty) {
    parts.add('exotic $exo');
  } else if (ideal.lockedExoticItemHash != null) {
    parts.add('exotic hash:${ideal.lockedExoticItemHash}');
  }
  for (final g in ideal.setBonusGoals) {
    parts.add('${g.minPieces}pc ${g.setBonusKey}');
  }
  for (final e in ideal.statTargets.entries) {
    parts.add('${e.key.wireName} ${e.value}');
  }
  if (parts.isEmpty) return 'no hard armor requirements';
  return parts.join('; ');
}

String _bestLine(BuildGapBestOwned best) {
  final combo = best.combination;
  if (combo == null) {
    return best.note ?? 'No complete kit from owned inventory.';
  }
  final pieces = [
    for (final p in combo.pieces)
      '${p.slot.wireName}:'
      '${(p.itemName ?? '').trim().isEmpty ? 'hash:${p.itemHash}' : p.itemName}',
  ].join(', ');
  if (best.statShortfalls.isEmpty) {
    return pieces;
  }
  final short = [
    for (final e in best.statShortfalls.entries)
      '${e.key.wireName} short by ${e.value}',
  ].join('; ');
  return '$pieces — $short';
}
