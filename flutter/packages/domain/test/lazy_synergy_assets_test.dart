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
      expect(reads == 0 && !lazy.didLoadCoverage, isTrue);
    });

    test('loadBuildLoops parses only when invoked', () async {
      var reads = 0;
      const min = '''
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
      expect(reads, equals(0));
      final first = await lazy.loadBuildLoops();
      expect(reads, 1);
      expect(first.isOk, isTrue);
      expect(first.index!.count, 1);
      final second = await lazy.loadBuildLoops();
      expect(reads, equals(1));
      expect(second.isOk, isTrue);
      expect(second.index!.lookup('AAAAAAAAAAA')?.loop, 'Do the thing.');
    });

    test('malformed asset read yields unavailable (synergy off)', () async {
      final lazy = LazySynergyAssets(
        readText: (key) async => '{truncated',
      );
      final malformed = await lazy.loadBuildLoops();
      expect(malformed.isUnavailable, isTrue);
      expect(malformed.index, isNull);
    });

    test('reader throw yields unavailable without escaping', () async {
      final lazy = LazySynergyAssets(
        readText: (key) async => throw StateError('boom'),
      );
      final coverage = await lazy.loadCoverageTable();
      expect(coverage.isUnavailable, isTrue);
      expect(coverage.table, isNull);
      final loops = await lazy.loadBuildLoops();
      expect(loops.isOk, isFalse);
      expect(loops.index?.count, isNull);
    });
  });
}
