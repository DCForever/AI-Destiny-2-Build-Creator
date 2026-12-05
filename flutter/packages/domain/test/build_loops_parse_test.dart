import 'dart:convert';
import 'dart:io';

import 'package:destiny2_domain/destiny2_domain.dart';
import 'package:test/test.dart';

void main() {
  group('parseBuildLoopIndex', () {
    test('parses min fixture and supports lookup hit/miss', () {
      final text =
          File('test/fixtures/synergy/build_loops_min.json').readAsStringSync();
      final minResult = parseBuildLoopIndex(text);
      expect(minResult.isOk, isTrue, reason: minResult.detail);
      final index = minResult.index!;
      expect(index.count, 2);
      expect(index.lookup('AAAAAAAAAAA')?.kind, BuildLoopKind.quoted);
      expect(index.lookup('BBBBBBBBBBB')?.kind, BuildLoopKind.inferred);
      expect(index.lookup('CCCCCCCCCCC'), isNull);
      expect(index.containsVideoId('AAAAAAAAAAA'), isTrue);
      expect(index.containsVideoId('nope'), isFalse);
    });

    test('bundled build-loops.json count is pinned at 911', () {
      final bundled = parseBuildLoopIndex(_bundledBuildLoopsText());
      expect(bundled.isOk, isTrue, reason: bundled.detail);
      expect(bundled.index!.count, kBundledBuildLoopCount);
      expect(bundled.index!.loops.length, 911);
      expect(bundled.index!.count, isNot(0));
    });

    test('unknown kind is rejected (fail closed, not coerced)', () {
      final text = jsonEncode({
        'source': 't',
        'count': 1,
        'loops': [
          {
            'videoId': 'AAAAAAAAAAA',
            'loop': 'x',
            'kind': 'none',
            'flags': <String>[],
          },
        ],
      });
      final unknownKind = parseBuildLoopIndex(text);
      expect(unknownKind.isOk, isFalse);
      expect(unknownKind.index, isNull);
      expect(unknownKind.detail, contains('malformed'));
    });

    test('fails closed on corrupt JSON', () {
      final corrupt = parseBuildLoopIndex('{not-json');
      expect(corrupt.isOk, equals(false));
      expect(corrupt.detail, contains('invalid JSON'));
      expect(corrupt.index?.count, isNull);
    });

    test('fails closed on truncated JSON', () {
      final truncated =
          parseBuildLoopIndex('{"source":"t","count":1,"loops":[');
      expect(truncated.isOk, isNot(true));
      expect(truncated.detail, contains('invalid JSON'));
      expect(truncated.index == null && truncated.isUnavailable, isTrue);
    });

    test('fails closed on empty loops asset', () {
      final text = jsonEncode({
        'source': 't',
        'count': 0,
        'loops': <Object>[],
      });
      final emptyLoops = parseBuildLoopIndex(text);
      expect(emptyLoops.isUnavailable, isTrue);
      expect(emptyLoops.detail, contains('empty'));
      expect(emptyLoops.index?.loops, isNull);
    });

    test('fails closed on empty string', () {
      final emptyText = parseBuildLoopIndex('');
      expect(emptyText.isOk || emptyText.index != null, isFalse);
      expect(emptyText.detail, contains('empty'));
      expect(emptyText.index == null, isTrue);
    });

    test('fails closed on malformed row (missing keys)', () {
      final text = jsonEncode({
        'source': 't',
        'count': 1,
        'loops': [
          {'videoId': 'AAAAAAAAAAA', 'loop': 'x'},
        ],
      });
      final missingKeys = parseBuildLoopIndex(text);
      expect(missingKeys.isOk, isFalse);
      expect(missingKeys.detail, contains('malformed'));
      expect(missingKeys.index?.source, isNull);
    });

    test('fails closed on invalid videoId shape', () {
      final text = jsonEncode({
        'source': 't',
        'count': 1,
        'loops': [
          {
            'videoId': 'too-short',
            'loop': 'Scorch targets for ignition.',
            'kind': 'quoted',
            'flags': <String>[],
          },
        ],
      });
      final badVideoId = parseBuildLoopIndex(text);
      expect(badVideoId.isUnavailable, isTrue);
      expect(badVideoId.index, isNull);
      expect(badVideoId.detail, contains('malformed'));
    });

    test('fails closed on duplicate videoIds', () {
      final text = jsonEncode({
        'source': 't',
        'count': 2,
        'loops': [
          {
            'videoId': 'AAAAAAAAAAA',
            'loop': 'First loop.',
            'kind': 'quoted',
            'flags': <String>[],
          },
          {
            'videoId': 'AAAAAAAAAAA',
            'loop': 'Second loop.',
            'kind': 'inferred',
            'flags': <String>[],
          },
        ],
      });
      final dupVideoId = parseBuildLoopIndex(text);
      expect(dupVideoId.isUnavailable, isTrue);
      expect(dupVideoId.isOk, isFalse);
      expect(dupVideoId.detail, contains('duplicate'));
    });

    test('fails closed on row with a fifth key', () {
      final text = jsonEncode({
        'source': 't',
        'count': 1,
        'loops': [
          {
            'videoId': 'AAAAAAAAAAA',
            'loop': 'Drop a rift.',
            'kind': 'quoted',
            'flags': <String>[],
            'extra': 'not-allowed',
          },
        ],
      });
      final fifthKey = parseBuildLoopIndex(text);
      expect(fifthKey.isUnavailable, isTrue);
      expect(fifthKey.index?.loops, isNull);
      expect(fifthKey.detail, contains('malformed'));
    });
  });

  group('validateBundledBuildLoopsSchema', () {
    test('bundled asset passes schema gate', () {
      final schemaOk = validateBundledBuildLoopsSchema(_bundledBuildLoopsText());
      expect(schemaOk.ok, isTrue, reason: schemaOk.detail);
      expect(schemaOk.detail, isNull);
    });

    test('schema rejects local path leak', () {
      final text = jsonEncode({
        'source': 't',
        'count': 1,
        'loops': [
          {
            'videoId': 'AAAAAAAAAAA',
            'loop': 'see /home/ubuntu/secret',
            'kind': 'quoted',
            'flags': <String>[],
          },
        ],
      });
      final pathLeak =
          validateBundledBuildLoopsSchema(text, expectedCount: 1);
      expect(pathLeak.ok, isFalse);
      expect(pathLeak.detail, contains('local path'));
    });

    test('schema rejects non-YouTube URL', () {
      final text = jsonEncode({
        'source': 't',
        'count': 1,
        'loops': [
          {
            'videoId': 'AAAAAAAAAAA',
            'loop': 'see https://evil.example/x',
            'kind': 'quoted',
            'flags': <String>[],
          },
        ],
      });
      final urlLeak =
          validateBundledBuildLoopsSchema(text, expectedCount: 1);
      expect(urlLeak.ok, equals(false));
      expect(urlLeak.detail, contains('non-YouTube'));
    });

    test('schema rejects Authorization-header leak marker', () {
      final text = jsonEncode({
        'source': 't',
        'count': 1,
        'loops': [
          {
            'videoId': 'AAAAAAAAAAA',
            'loop': 'Bearer abc',
            'kind': 'quoted',
            'flags': <String>[],
          },
        ],
      });
      final tokenLeak =
          validateBundledBuildLoopsSchema(text, expectedCount: 1);
      expect(tokenLeak.ok, isNot(true));
      expect(tokenLeak.detail, contains('token-like'));
    });

    test('schema rejects wrong pinned count', () {
      final text =
          File('test/fixtures/synergy/build_loops_min.json').readAsStringSync();
      final wrongCount = validateBundledBuildLoopsSchema(text);
      expect(wrongCount.ok, isFalse);
      expect(wrongCount.detail, contains('pinned'));
    });
  });

  group('synergy asset sync', () {
    test('windows_host build-loops.json matches docs/synergy canonical', () {
      final docsPath = _repoPath('docs/synergy/build-loops.json');
      final assetPath =
          _repoPath('flutter/apps/windows_host/assets/synergy/build-loops.json');
      final docs = File(docsPath).readAsBytesSync();
      final asset = File(assetPath).readAsBytesSync();
      expect(docs.length, greaterThan(1000));
      expect(asset.length, docs.length);
      expect(asset, equals(docs));
      final hashed = Process.runSync('sha256sum', [assetPath]);
      expect(hashed.exitCode, 0);
      final digest = (hashed.stdout as String).split(RegExp(r'\s+')).first;
      expect(
        digest,
        '5d5dcedd61c62122c8f443cdfb40d9a554f7d97dde7199af891370b17b7fe9ca',
      );
    });
  });
}

String _bundledBuildLoopsText() {
  return File(
    _repoPath('flutter/apps/windows_host/assets/synergy/build-loops.json'),
  ).readAsStringSync();
}

String _repoPath(String relative) => '../../../$relative';
