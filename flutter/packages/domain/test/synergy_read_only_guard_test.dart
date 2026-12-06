import 'dart:convert';
import 'dart:io';

import 'package:test/test.dart';

/// Banned file-write, delete, rename, I/O, and network symbols across all
/// warlock_matrix, synergy_assets, and synergy_profile production sources.
const List<String> kSynergyReadOnlyBannedPatterns = <String>[
  'dart:io',
  'File(',
  'Directory(',
  'IOSink',
  'openWrite',
  'writeAsString',
  'writeAsBytes',
  'FileMode.write',
  '.delete(',
  'deleteSync',
  '.rename(',
  'renameSync',
  '.create(',
  'createSync',
  'HttpClient',
  'package:http',
  'Socket',
  'WebSocket',
  'BungieWriteClient',
  'url_launcher',
  'package:url_launcher',
];

/// Exact production Dart source counts (exclude test/) so new files cannot
/// silently skip the read-only source scan.
const int kWarlockMatrixSourceCount = 6;
const int kSynergyAssetsSourceCount = 6;
const int kSynergyProfileSourceCount = 4;
const int kOptimizerSynergySourceCount = 1;
const int kWindowsHostSynergySourceCount = 2;

void main() {
  test('warlock_matrix, synergy_assets, and synergy_profile stay read-only', () {
    final flutterRoot = _findFlutterRoot();
    final warlockFiles = _dartFilesUnder(
      '${flutterRoot.path}/packages/domain/lib/src/warlock_matrix',
    );
    final assetFiles = _dartFilesUnder(
      '${flutterRoot.path}/packages/domain/lib/src/synergy_assets',
    );
    final profileFiles = _dartFilesUnder(
      '${flutterRoot.path}/packages/domain/lib/src/synergy_profile',
    );
    final optimizerSynergy = File(
      '${flutterRoot.path}/packages/domain/lib/src/evaluators/optimizer_synergy.dart',
    );
    final hostSynergyFiles = _dartFilesUnder(
      '${flutterRoot.path}/apps/windows_host/lib/synergy',
    );

    expect(
      warlockFiles,
      hasLength(kWarlockMatrixSourceCount),
      reason: 'warlock_matrix source count mismatch',
    );
    expect(
      assetFiles,
      hasLength(kSynergyAssetsSourceCount),
      reason: 'synergy_assets source count mismatch',
    );
    expect(
      profileFiles,
      hasLength(kSynergyProfileSourceCount),
      reason: 'synergy_profile source count mismatch',
    );
    expect(
      optimizerSynergy.existsSync(),
      isTrue,
      reason: 'missing evaluators/optimizer_synergy.dart',
    );
    expect(
      hostSynergyFiles,
      hasLength(kWindowsHostSynergySourceCount),
      reason: 'windows_host/lib/synergy source count mismatch '
          '(expected $kWindowsHostSynergySourceCount host files)',
    );

    final allFiles = <File>[
      ...warlockFiles,
      ...assetFiles,
      ...profileFiles,
      optimizerSynergy,
      ...hostSynergyFiles,
    ];
    final violations = <String>[];
    for (final file in allFiles) {
      violations.addAll(
        _findViolations(file.readAsStringSync(), filePath: file.path),
      );
    }

    expect(
      violations,
      isEmpty,
      reason: 'synergy & matrix sources must stay pure/read-only:\n'
          '${violations.join('\n')}',
    );
  });

  test('read-only scanner catches planted write, delete, rename, and IOSink', () {
    const planted = '''
import 'dart:io';
void bad(File f, IOSink sink) {
  f.writeAsStringSync('x');
  f.openWrite();
  f.deleteSync();
  f.renameSync('y');
}
''';
    final hits = _findViolations(planted, filePath: 'planted.dart');
    expect(hits.isEmpty, isFalse);
    expect(hits.any((h) => h.contains('dart:io')), isTrue);
    expect(hits.any((h) => h.contains('IOSink')), isTrue);
    expect(hits.any((h) => h.contains('writeAsString')), isTrue);
    expect(hits.any((h) => h.contains('openWrite')), isTrue);
    expect(hits.any((h) => h.contains('deleteSync')), isTrue);
    expect(hits.any((h) => h.contains('renameSync')), isTrue);
  });

  test('read-only scanner bans planted url_launcher imports', () {
    const planted = '''
import 'package:url_launcher/url_launcher.dart';
void open() {}
''';
    final hits = _findViolations(planted, filePath: 'planted_launcher.dart');
    expect(hits.isEmpty, isFalse);
    expect(hits.any((h) => h.contains('url_launcher')), isTrue);
    // Negative: plain source without launcher must not trip the ban.
    expect(
      _findViolations('const x = 1;', filePath: 'clean.dart'),
      isEmpty,
    );
  });

  test('project-build-loops refuses --out when parent dir is symlink outside',
      () {
    final repoRoot = _findRepoRoot();
    final script = File(
      '${repoRoot.path}/scripts/synergy/project-build-loops.mjs',
    );
    expect(
      script.readAsStringSync(),
      contains('assertAllowedOutPath'),
    );

    final tmp = Directory.systemTemp.createTempSync('synergy-out-parent-');
    final outsideDir = Directory('${tmp.path}/outside')..createSync();
    final outsideFile = File('${outsideDir.path}/escape.json');
    outsideFile.writeAsStringSync('{"keep":true}\n');

    final linkParent = Directory(
      '${repoRoot.path}/docs/synergy/.self-test-out-parent-link',
    );
    if (linkParent.existsSync()) {
      linkParent.deleteSync(recursive: true);
    }
    // Symlink docs/synergy/.self-test-out-parent-link → temp outside dir.
    Link(linkParent.path).createSync(outsideDir.path);

    final outViaLink =
        '${linkParent.path}/escape.json';
    final input = File('${tmp.path}/one.jsonl')
      ..writeAsStringSync(
        '${jsonEncode({
              'videoId': 'PARENTLINK1',
              'status': 'ok',
              'loop': 'Scorch',
              'kind': 'quoted',
              'flags': <String>[],
            })}\n',
      );

    final before = outsideFile.readAsStringSync();
    final result = Process.runSync(
      'node',
      [
        script.path,
        '--source',
        'parent-symlink-guard',
        '--out',
        outViaLink,
        input.path,
      ],
    );
    final after = outsideFile.readAsStringSync();

    // Cleanup before asserts so failures still leave the tree clean.
    if (linkParent.existsSync()) {
      linkParent.deleteSync(recursive: true);
    }
    tmp.deleteSync(recursive: true);

    expect(result.exitCode, isNot(0));
    expect(after, equals(before));
  });
}

List<String> _findViolations(String text, {required String filePath}) {
  final hits = <String>[];
  for (final pattern in kSynergyReadOnlyBannedPatterns) {
    if (text.contains(pattern)) {
      hits.add('$filePath: contains "$pattern"');
    }
  }
  return hits;
}

List<File> _dartFilesUnder(String dirPath) {
  final dir = Directory(dirPath);
  if (!dir.existsSync()) {
    throw StateError('missing expected source directory: $dirPath');
  }
  final files = <File>[];
  for (final entity in dir.listSync(recursive: true)) {
    if (entity is File && entity.path.endsWith('.dart')) {
      files.add(entity);
    }
  }
  files.sort((a, b) => a.path.compareTo(b.path));
  return files;
}

Directory _findFlutterRoot() {
  var dir = Directory.current;
  for (var i = 0; i < 8; i++) {
    if (Directory('${dir.path}/packages/domain').existsSync()) return dir;
    if (Directory('${dir.path}/flutter/packages/domain').existsSync()) {
      return Directory('${dir.path}/flutter');
    }
    final parent = dir.parent;
    if (parent.path == dir.path) break;
    dir = parent;
  }
  throw StateError('flutter root not found from ${Directory.current.path}');
}

Directory _findRepoRoot() {
  var dir = Directory.current;
  for (var i = 0; i < 10; i++) {
    if (File('${dir.path}/scripts/synergy/project-build-loops.mjs')
        .existsSync()) {
      return dir;
    }
    final parent = dir.parent;
    if (parent.path == dir.path) break;
    dir = parent;
  }
  throw StateError('repo root not found from ${Directory.current.path}');
}
