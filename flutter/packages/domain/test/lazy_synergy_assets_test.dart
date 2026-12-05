import 'package:destiny2_domain/destiny2_domain.dart';
import 'package:test/test.dart';

void main() {
  group('LazySynergyAssets', () {
    test('does not call reader until a load is requested', () async {
      var reads = 0;
      final lazy = LazySynergyAssets(
        readText: (key) async {
          reads += 1;
          return '{"source":"t","count":0,"loops":[]}';
        },
      );
      expect(reads, 0);
      expect(lazy.didLoadCoverage, isFalse);
      expect(lazy.didLoadBuildLoops, isFalse);
      expect(reads, 0);
    });

    test('loadBuildLoops parses only when invoked', () async {
      var reads = 0;
      final min = '''
{
  "source": "fixture",
  "count": 1,
  "loops": [
    {
      "videoId": "AAAAAAAAAAA",
      "loop": "Do the thing.",
      "kind": "quoted",
      "flags": []
    }
  ]
}
''';
      final lazy = LazySynergyAssets(
        readText: (key) async {
          reads += 1;
          expect(key, kSynergyBuildLoopsAssetKey);
          return min;
        },
      );
      expect(reads, 0);
      final result = await lazy.loadBuildLoops();
      expect(reads, 1);
      expect(result.isOk, isTrue);
      expect(result.index!.count, 1);
      // Cached — second call does not re-read.
      final again = await lazy.loadBuildLoops();
      expect(reads, 1);
      expect(again.isOk, isTrue);
      expect(again.index!.lookup('AAAAAAAAAAA')?.loop, 'Do the thing.');
    });

    test('malformed asset read yields unavailable (synergy off)', () async {
      final lazy = LazySynergyAssets(
        readText: (key) async => '{truncated',
      );
      final result = await lazy.loadBuildLoops();
      expect(result.isUnavailable, isTrue);
      expect(result.index, isNull);
    });

    test('reader throw yields unavailable without escaping', () async {
      final lazy = LazySynergyAssets(
        readText: (key) async => throw StateError('boom'),
      );
      final coverage = await lazy.loadCoverageTable();
      expect(coverage.isUnavailable, isTrue);
      expect(coverage.table, isNull);
      final loops = await lazy.loadBuildLoops();
      expect(loops.isUnavailable, isTrue);
      expect(loops.index, isNull);
    });
  });
}
