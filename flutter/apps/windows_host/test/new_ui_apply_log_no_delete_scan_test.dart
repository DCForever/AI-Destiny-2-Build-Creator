import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:path/path.dart' as p;

/// Scans `lib/new_ui/apply/` for dismantle / item-delete / File.delete APIs.
///
/// Allowed `.delete(` hit for this PR: atomic `.tmp` cleanup in
/// `apply_log_store.dart` — exact line `await tmp.delete();` (receiver `tmp`).
/// Any other hit fails. The PR 115 twin `character_backup_build_store.dart`
/// uses the same exact line/receiver and is allowlisted so a directory-wide
/// `.delete(` scan can pass without weakening the matcher.
void main() {
  test(
      '0 dismantles and 0 deletions: apply/ only allows tmp cleanup deletes',
      () async {
    final applyDir = Directory('lib/new_ui/apply');
    expect(
      await applyDir.exists(),
      isTrue,
      reason: 'test cwd must be flutter/apps/windows_host',
    );
    final dartFiles = await applyDir
        .list(recursive: true)
        .where((e) => e is File && e.path.endsWith('.dart'))
        .cast<File>()
        .toList();
    expect(dartFiles.length, greaterThanOrEqualTo(1));

    const forbiddenSubstrings = <String>[
      'Dismantle',
      'deleteItem',
      'deleteSync',
    ];
    // Exact trimmed line + basename. Receiver must be `tmp`.
    const allowedDeleteLine = 'await tmp.delete();';
    const allowedDeleteBasenames = <String>{
      'apply_log_store.dart',
      // Pre-existing PR 115 atomic-write cleanup (same exact line/receiver).
      'character_backup_build_store.dart',
    };

    final hits = <String>[];
    var allowedHits = 0;
    for (final file in dartFiles) {
      final basename = p.basename(file.path);
      final lines = await file.readAsLines();
      for (var i = 0; i < lines.length; i++) {
        final raw = lines[i];
        final trimmed = raw.trim();
        final lineNo = i + 1;
        for (final needle in forbiddenSubstrings) {
          if (raw.contains(needle)) {
            hits.add('$basename:$lineNo contains $needle → $trimmed');
          }
        }
        if (!raw.contains('.delete(')) continue;
        if (allowedDeleteBasenames.contains(basename) &&
            trimmed == allowedDeleteLine) {
          allowedHits += 1;
          continue;
        }
        hits.add(
          '$basename:$lineNo unexpected .delete( → $trimmed '
          '(allowed only `$allowedDeleteLine` in $allowedDeleteBasenames)',
        );
      }
    }

    expect(hits, isEmpty, reason: hits.join('\n'));
    expect(
      allowedHits,
      allowedDeleteBasenames.length,
      reason: 'each allowlisted file must contribute exactly one tmp.delete',
    );
  });
}
