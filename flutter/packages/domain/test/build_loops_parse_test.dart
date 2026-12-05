import 'dart:convert';
import 'dart:io';

import 'package:destiny2_domain/destiny2_domain.dart';
import 'package:test/test.dart';

void main() {
  group('parseBuildLoopIndex', () {
    test('parses min fixture and supports lookup hit/miss', () {
      final text =
          File('test/fixtures/synergy/build_loops_min.json').readAsStringSync();
      final result = parseBuildLoopIndex(text);
      expect(result.isOk, isTrue, reason: result.detail);
      final index = result.index!;
      expect(index.count, 2);
      expect(index.lookup('AAAAAAAAAAA')?.kind, BuildLoopKind.quoted);
      expect(index.lookup('BBBBBBBBBBB')?.kind, BuildLoopKind.inferred);
      expect(index.lookup('CCCCCCCCCCC'), isNull);
      expect(index.containsVideoId('AAAAAAAAAAA'), isTrue);
      expect(index.containsVideoId('nope'), isFalse);
    });

    test('bundled build-loops.json count is pinned at 911', () {
      final text = _bundledBuildLoopsText();
      final result = parseBuildLoopIndex(text);
      expect(result.isOk, isTrue, reason: result.detail);
      expect(result.index!.count, kBundledBuildLoopCount);
      expect(result.index!.loops.length, 911);
      expect(result.index!.count, isNot(0));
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
      final result = parseBuildLoopIndex(text);
      expect(result.isOk, isFalse);
      expect(result.index, isNull);
      expect(result.detail, contains('malformed'));
    });

    test('fails closed on corrupt JSON', () {
      final result = parseBuildLoopIndex('{not-json');
      expect(result.isOk, isFalse);
      expect(result.detail, contains('invalid JSON'));
      expect(result.index, isNull);
    });

    test('fails closed on truncated JSON', () {
      final result = parseBuildLoopIndex('{"source":"t","count":1,"loops":[');
      expect(result.isOk, isFalse);
      expect(result.detail, contains('invalid JSON'));
      expect(result.index == null && result.isUnavailable, isTrue);
    });

    test('fails closed on empty loops asset', () {
      final text = jsonEncode({
        'source': 't',
        'count': 0,
        'loops': <Object>[],
      });
      final result = parseBuildLoopIndex(text);
      expect(result.isOk, isFalse);
      expect(result.detail, contains('empty'));
      expect(result.index, isNull);
    });

    test('fails closed on empty string', () {
      final result = parseBuildLoopIndex('');
      expect(result.isOk, isFalse);
      expect(result.detail, contains('empty'));
      expect(result.index == null, isTrue);
    });

    test('fails closed on malformed row (missing keys)', () {
      final text = jsonEncode({
        'source': 't',
        'count': 1,
        'loops': [
          {'videoId': 'AAAAAAAAAAA', 'loop': 'x'},
        ],
      });
      final result = parseBuildLoopIndex(text);
      expect(result.isOk, isFalse);
      expect(result.detail, contains('malformed'));
      expect(result.index, isNull);
    });
  });

  group('validateBundledBuildLoopsSchema', () {
    test('bundled asset passes schema gate', () {
      final text = _bundledBuildLoopsText();
      final result = validateBundledBuildLoopsSchema(text);
      expect(result.ok, isTrue, reason: result.detail);
      expect(result.detail, isNull);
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
      final result = validateBundledBuildLoopsSchema(text, expectedCount: 1);
      expect(result.ok, isFalse);
      expect(result.detail, contains('local path'));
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
      final result = validateBundledBuildLoopsSchema(text, expectedCount: 1);
      expect(result.ok, isFalse);
      expect(result.detail, contains('non-YouTube'));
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
      final result = validateBundledBuildLoopsSchema(text, expectedCount: 1);
      expect(result.ok, isFalse);
      expect(result.detail, contains('token-like'));
    });

    test('schema rejects wrong pinned count', () {
      final text =
          File('test/fixtures/synergy/build_loops_min.json').readAsStringSync();
      final result = validateBundledBuildLoopsSchema(text);
      expect(result.ok, isFalse);
      expect(result.detail, contains('pinned'));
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
