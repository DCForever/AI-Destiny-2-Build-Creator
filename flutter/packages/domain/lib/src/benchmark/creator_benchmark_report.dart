/// Markdown formatting for creator benchmark reports.
library;

import 'creator_benchmark_types.dart';

/// Markdown summary for CI artifacts / PR proof.
String creatorBenchmarkReportMarkdown(CreatorBenchmarkReport report) {
  final buf = StringBuffer();
  buf.writeln('# Creator-loadout optimizer benchmark');
  buf.writeln();
  buf.writeln('- Ranking mode: `${report.rankingMode.name}`');
  buf.writeln('- Total builds: ${report.total}');
  buf.writeln(
    '- Pass rate: ${(report.passRate * 100).toStringAsFixed(2)}% '
    '(${report.passed}/${report.total})',
  );
  buf.writeln(
    '- Baseline floor: ${(report.baselineFloor * 100).toStringAsFixed(2)}%',
  );
  buf.writeln(
    '- Exotic met: ${(report.exoticRate * 100).toStringAsFixed(2)}%',
  );
  buf.writeln(
    '- Set bonus met: ${(report.setBonusRate * 100).toStringAsFixed(2)}%',
  );
  if (report.statConstraintsRate != null) {
    buf.writeln(
      '- Stat constraints met: '
      '${(report.statConstraintsRate! * 100).toStringAsFixed(2)}%',
    );
  } else {
    buf.writeln('- Stat constraints met: n/a (none in snapshot)');
  }
  if (report.topPriorityRate != null) {
    buf.writeln(
      '- Top-priority rank: '
      '${(report.topPriorityRate! * 100).toStringAsFixed(2)}%',
    );
  }
  buf.writeln();
  buf.writeln('## Failures (${report.failures.length})');
  if (report.failures.isEmpty) {
    buf.writeln('_None_');
  } else {
    for (final f in report.failures) {
      buf.writeln(
        '- `${f.dimId}` ${f.name} (${f.season}): '
        'exotic=${f.exoticMet} set=${f.setBonusMet} '
        'constraints=${f.statConstraintsMet} priority=${f.topPriorityMet}'
        '${f.notes.isEmpty ? "" : " — ${f.notes.join("; ")}"}',
      );
    }
  }
  buf.writeln();
  buf.writeln('## Bugs found (${report.bugs.length})');
  if (report.bugs.isEmpty) {
    buf.writeln(
      '_None — every failure either lacked a satisfiable kit signal or '
      'was a soft criterion only._',
    );
  } else {
    for (final b in report.bugs) {
      buf.writeln(
        '- `${b.dimId}` ${b.name}: ${b.notes.join("; ")}'
        '${b.emptyReasonCode != null ? " [${b.emptyReasonCode}]" : ""}',
      );
    }
  }
  return buf.toString();
}
