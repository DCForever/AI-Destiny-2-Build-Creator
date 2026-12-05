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
];

/// Exact production Dart source counts (exclude test/) so new files cannot
/// silently skip the read-only source scan.
const int kWarlockMatrixSourceCount = 5;
const int kSynergyAssetsSourceCount = 6;
const int kSynergyProfileSourceCount = 3;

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

    final allFiles = <File>[
      ...warlockFiles,
      ...assetFiles,
      ...profileFiles,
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
