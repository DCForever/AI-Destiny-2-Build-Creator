/// Markdown formatting for creator benchmark reports.
library;

import 'creator_benchmark.dart';
import 'creator_benchmark_types.dart';

/// Markdown summary for CI artifacts / PR proof.
String creatorBenchmarkReportMarkdown(CreatorBenchmarkReport report) {
  final buf = StringBuffer();
  buf.writeln('# Creator-loadout optimizer benchmark');
  buf.writeln();
  buf.writeln('## Formula');
  buf.writeln();
  buf.writeln(
    '```\n'
    'graded = hardGate * '
    '(${kCreatorBenchmarkClosenessWeight} * closeness + '
    '${kCreatorBenchmarkRankWeight} * rankComponent)\n'
    'hardGate = 1 iff exotic + setGoals + statConstraints hold on top-1\n'
    'closeness = obj(optTop) / obj(oracleBest)  // priority-weighted\n'
    'rankComponent = (N - r + 1) / N if oracle-best at rank r in top-N else 0\n'
    '```',
  );
  buf.writeln();
  buf.writeln('- Ranking mode: `${report.rankingMode.name}`');
  if (report.synergyMeanScore != null) {
    buf.writeln(
      '- Synergy mode mean (PR C seam; currently = standard): '
      '${report.synergyMeanScore!.toStringAsFixed(4)}',
    );
  }
  buf.writeln('- Total builds: ${report.total}');
  buf.writeln('- Oracle skipped (over cap): ${report.oracleSkipped}');
  buf.writeln(
    '- Oracle always satisfiable (non-skipped): '
    '${report.oracleAlwaysSatisfiable}',
  );
  buf.writeln('- Mean graded score: ${report.meanScore.toStringAsFixed(4)}');
  buf.writeln(
    '- Median graded score: ${report.medianScore.toStringAsFixed(4)}',
  );
  buf.writeln('- p10 graded score: ${report.p10Score.toStringAsFixed(4)}');
  buf.writeln(
    '- Top-1 equals oracle: '
    '${(report.top1MatchRate * 100).toStringAsFixed(2)}%',
  );
  if (report.meanOracleRank != null) {
    buf.writeln(
      '- Mean rank of oracle best (when in top-N): '
      '${report.meanOracleRank!.toStringAsFixed(2)}',
    );
  }
  buf.writeln(
    '- Regression floor (mean): '
    '${report.baselineFloor.toStringAsFixed(4)}',
  );
  buf.writeln();
  buf.writeln('## Worst 20 builds');
  if (report.worst.isEmpty) {
    buf.writeln('_None_');
  } else {
    for (final w in report.worst) {
      buf.writeln(
        '- `${w.dimId}` ${w.name}: score=${w.gradedScore.toStringAsFixed(4)} '
        'gate=${w.hardGate} close=${w.closeness.toStringAsFixed(3)} '
        'rankComp=${w.rankComponent.toStringAsFixed(3)} '
        'top1=${w.top1EqualsOracle} oracleRank=${w.oracleRank}',
      );
    }
  }
  buf.writeln();
  buf.writeln('## Bugs found (${report.bugs.length})');
  if (report.bugs.isEmpty) {
    buf.writeln(
      '_None — no satisfiable build where optimizer top-1 missed the '
      'oracle best while hard constraints held._',
    );
  } else {
    for (final b in report.bugs) {
      buf.writeln(
        '- `${b.dimId}` ${b.name}: score=${b.gradedScore.toStringAsFixed(4)} '
        'optObj=${b.optimizerObjective} oracleObj=${b.oracleObjective}'
        '${b.notes.isEmpty ? "" : " — ${b.notes.join("; ")}"}',
      );
    }
  }
  return buf.toString();
}

/// Aggregate-only markdown for optional real-inventory runs (no CSV item rows).
String realInventoryReportMarkdown(Map<String, Object?> analysis) {
  final buf = StringBuffer();
  buf.writeln('# Creator benchmark — real inventory (aggregates only)');
  buf.writeln();
  buf.writeln('- Builds run: ${analysis['buildsRun']}');
  buf.writeln('- Warlock candidates: ${analysis['warlockCandidates']}');
  buf.writeln('- Oracle skipped: ${analysis['oracleSkipped']}');
  buf.writeln(
    '- Hard-constraint satisfiable: ${analysis['hardConstraintSatisfiable']}',
  );
  final unsat = analysis['unsatisfiable'];
  if (unsat is Map) {
    buf.writeln('- Unsatisfiable missingExotic: ${unsat['missingExotic']}');
    buf.writeln(
      '- Unsatisfiable notEnoughSetPieces: ${unsat['notEnoughSetPieces']}',
    );
    buf.writeln(
      '- Unsatisfiable statConstraintsUnreachable: '
      '${unsat['statConstraintsUnreachable']}',
    );
  }
  buf.writeln('- Partition sum: ${analysis['partitionSum']}');
  buf.writeln();

  void writeTop(String title, Object? rows) {
    buf.writeln('## $title');
    if (rows is! List || rows.isEmpty) {
      buf.writeln('_None_');
      buf.writeln();
      return;
    }
    for (final row in rows) {
      if (row is! Map) continue;
      buf.writeln('- ${row['name']}: ${row['count']}');
    }
    buf.writeln();
  }

  writeTop('Top missing exotics (by build count)', analysis['topMissingExotics']);
  writeTop('Top missing sets (by build count)', analysis['topMissingSets']);

  final among = analysis['amongSatisfiable'];
  buf.writeln('## Among satisfiable');
  if (among is Map) {
    final top1 = among['top1EqualsOracleShare'];
    final top1Pct = top1 is num ? (top1 * 100).toStringAsFixed(2) : top1;
    buf.writeln('- Count: ${among['count']}');
    buf.writeln('- Top-1 equals oracle: $top1Pct%');
    buf.writeln('- Mean graded score: ${among['meanScore']}');
    buf.writeln('- Median graded score: ${among['medianScore']}');
    buf.writeln('- p10 graded score: ${among['p10Score']}');
    buf.writeln('- Mean oracle rank: ${among['meanOracleRank']}');
    buf.writeln();
    buf.writeln('### Worst 10');
    final worst = among['worst10'];
    if (worst is List) {
      for (final w in worst) {
        if (w is! Map) continue;
        buf.writeln(
          '- `${w['dimId']}` ${w['name']}: score=${w['gradedScore']}',
        );
      }
    }
  }
  buf.writeln();
  buf.writeln('## Bugs (top-1 misses oracle with gap > 0)');
  final bugs = analysis['bugs'];
  if (bugs is! List || bugs.isEmpty) {
    buf.writeln('_None_');
  } else {
    for (final b in bugs) {
      if (b is! Map) continue;
      buf.writeln(
        '- `${b['dimId']}` ${b['name']}: score=${b['gradedScore']} '
        'gap=${b['scoreGap']}',
      );
    }
  }
  buf.writeln();
  buf.writeln('## Per-build gap reports (owned inventory shortfalls)');
  buf.writeln('- Builds with gaps: ${analysis['gapReportCount'] ?? 0}');
  final gapRows = analysis['perBuildGapReports'];
  if (gapRows is! List || gapRows.isEmpty) {
    buf.writeln('_None_');
  } else {
    for (final row in gapRows) {
      if (row is! Map) continue;
      final gr = row['gapReport'];
      final summaries = <String>[];
      if (gr is Map) {
        final gaps = gr['gaps'];
        if (gaps is List) {
          for (final g in gaps) {
            if (g is Map && g['summary'] != null) {
              summaries.add('${g['summary']}');
            }
          }
        }
      }
      buf.writeln(
        '- `${row['dimId']}` ${row['name']}: '
        '${summaries.isEmpty ? "(see JSON)" : summaries.join("; ")}',
      );
    }
  }
  buf.writeln();
  return buf.toString();
}
