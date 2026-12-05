import 'dart:convert';
import 'dart:io';

import 'package:destiny2_domain/destiny2_domain.dart';
import 'package:test/test.dart';

void main() {
  late SynergyCoverageLoadResult bundledCoverage;
  late BuildLoopsLoadResult bundledLoops;

  setUpAll(() {
    final csvText = File(
      _repoPath('flutter/apps/windows_host/assets/synergy/coverage-table.csv'),
    ).readAsStringSync();
    bundledCoverage = parseSynergyCoverageTable(csvText);

    final loopsText = File(
      _repoPath('flutter/apps/windows_host/assets/synergy/build-loops.json'),
    ).readAsStringSync();
    bundledLoops = parseBuildLoopIndex(loopsText);
  });

  group('extractYoutubeVideoId', () {
    test('parses watch, youtu.be, and shorts URLs', () {
      expect(
        extractYoutubeVideoId(
          'https://www.youtube.com/watch?v=hUYGgtZImNM&t=30s',
        ),
        'hUYGgtZImNM',
      );
      expect(
        extractYoutubeVideoId('https://youtu.be/hUYGgtZImNM?si=abc'),
        'hUYGgtZImNM',
      );
      expect(
        extractYoutubeVideoId('https://youtube.com/shorts/hUYGgtZImNM'),
        'hUYGgtZImNM',
      );
      expect(
        extractYoutubeVideoId('https://m.youtube.com/watch?v=AAAAAAAAAAA'),
        'AAAAAAAAAAA',
      );
    });

    test('rejects non-YouTube, invalid IDs, and non-HTTP schemes', () {
      expect(
        extractYoutubeVideoId('https://example.com/watch?v=hUYGgtZImNM'),
        isNull,
      );
      expect(
        extractYoutubeVideoId('https://youtu.be/short'),
        isNull,
      );
      expect(
        extractYoutubeVideoId('file:///hUYGgtZImNM'),
        isNull,
      );
      expect(
        extractYoutubeVideoId('https://youtube.com/shorts/hUYGgtZImNM/extra'),
        isNull,
      );
      expect(extractYoutubeVideoId(''), isNull);
      expect(extractYoutubeVideoId(null), isNull);
    });
  });

  group('Boots of the Assembler / Solar fixture (dim.gg/fc5dmnq)', () {
    test('extracts healing, overshield, and Lumina-related tags offline', () {
      expect(bundledCoverage.isOk, isTrue, reason: bundledCoverage.detail);
      expect(bundledLoops.isOk, isTrue, reason: bundledLoops.detail);

      final matrixText = File(
        'test/fixtures/synergy/boots_assembler_solar_matrix.json',
      ).readAsStringSync();
      final rows = parseWarlockMatrix(jsonDecode(matrixText));
      expect(rows, hasLength(1));
      final row = rows.single;
      expect(row.dimLink, 'https://dim.gg/fc5dmnq/Solar');
      expect(row.loop, contains('Blessing of the Sky'));
      expect(row.does, contains('overshields'));
      expect(row.note, contains('Lumina'));

      final profile = buildSynergyProfile(
        input: BuildSynergyProfileInput.fromWarlockMatrix(
          row,
          perkNames: const ['Blessing of Order'],
        ),
        coverage: bundledCoverage,
        buildLoops: bundledLoops,
      );

      // Healing tags from matrix_loop ("Heal" + Blessing of the Sky) and Well.
      expect(profile.tagFor('Heal')?.origin, SynergyTagOrigin.matrixLoop);
      expect(
        profile.weightOf('Heal'),
        kSynergyOriginWeights[SynergyTagOrigin.matrixLoop],
      );
      expect(profile.hasTag('Restoration'), isTrue);

      // Overshield tag from matrix does ("overshields").
      expect(
        profile.tagFor('Void Overshield')?.origin,
        SynergyTagOrigin.does,
      );
      expect(
        profile.weightOf('Void Overshield'),
        kSynergyOriginWeights[SynergyTagOrigin.does],
      );

      // Lumina-related tags: Blessing of the Sky -> weapon damage (matrixLoop),
      // Blessing of Order -> Hand Cannon + Class ability energy (kit).
      expect(
        profile.tagFor('weapon damage')?.origin,
        SynergyTagOrigin.matrixLoop,
      );
      expect(profile.tagFor('Hand Cannon')?.origin, SynergyTagOrigin.kit);
      expect(profile.hasTag('Class ability energy'), isTrue);

      // Matrix loop wins over the inferred job loop for hUYGgtZImNM.
      final inferredOnly = profile.tags
          .where((t) => t.origin == SynergyTagOrigin.inferredLoop)
          .toList();
      expect(inferredOnly, isEmpty);
    });
  });

  group('origin precedence and weighting', () {
    test('const weight table satisfies matrix == quoted > does/note/kit > inferred', () {
      final matrixW = kSynergyOriginWeights[SynergyTagOrigin.matrixLoop]!;
      final quotedW = kSynergyOriginWeights[SynergyTagOrigin.quotedLoop]!;
      final doesW = kSynergyOriginWeights[SynergyTagOrigin.does]!;
      final noteW = kSynergyOriginWeights[SynergyTagOrigin.note]!;
      final kitW = kSynergyOriginWeights[SynergyTagOrigin.kit]!;
      final inferredW = kSynergyOriginWeights[SynergyTagOrigin.inferredLoop]!;

      expect(matrixW, quotedW);
      expect(matrixW, greaterThan(doesW));
      expect(matrixW, greaterThan(noteW));
      expect(matrixW, greaterThan(kitW));
      expect(doesW, greaterThan(inferredW));
      expect(noteW, greaterThan(inferredW));
      expect(kitW, greaterThan(inferredW));
    });

    test('inferred-only loop tag weighs strictly less than quoted or matrix', () {
      final loops = parseBuildLoopIndex(
        jsonEncode({
          'source': 'test',
          'count': 2,
          'loops': [
            {
              'videoId': 'QUOTED11111',
              'loop': 'Apply Scorch to trigger Ignition.',
              'kind': 'quoted',
              'flags': <String>[],
            },
            {
              'videoId': 'INFERRED111',
              'loop': 'Apply Scorch to trigger Ignition.',
              'kind': 'inferred',
              'flags': <String>[],
            },
          ],
        }),
      );

      final inferredProfile = buildSynergyProfile(
        input: const BuildSynergyProfileInput(
          sourceUrl: 'https://youtu.be/INFERRED111',
        ),
        coverage: bundledCoverage,
        buildLoops: loops,
      );
      final quotedProfile = buildSynergyProfile(
        input: const BuildSynergyProfileInput(
          sourceUrl: 'https://www.youtube.com/watch?v=QUOTED11111',
        ),
        coverage: bundledCoverage,
        buildLoops: loops,
      );
      final matrixProfile = buildSynergyProfile(
        input: const BuildSynergyProfileInput(
          matrixLoop: 'Apply Scorch to trigger Ignition.',
        ),
        coverage: bundledCoverage,
        buildLoops: loops,
      );

      expect(
        inferredProfile.tagFor('Scorch')?.origin,
        SynergyTagOrigin.inferredLoop,
      );
      expect(
        quotedProfile.tagFor('Scorch')?.origin,
        SynergyTagOrigin.quotedLoop,
      );
      expect(
        matrixProfile.tagFor('Scorch')?.origin,
        SynergyTagOrigin.matrixLoop,
      );
      expect(
        inferredProfile.weightOf('Scorch'),
        lessThan(quotedProfile.weightOf('Scorch')),
      );
      expect(
        inferredProfile.weightOf('Scorch'),
        lessThan(matrixProfile.weightOf('Scorch')),
      );
      expect(
        quotedProfile.weightOf('Scorch'),
        equals(matrixProfile.weightOf('Scorch')),
      );
    });

    test('matrix loop wins overlap and job loop supplies only missing tags', () {
      final loops = parseBuildLoopIndex(
        jsonEncode({
          'source': 'test',
          'count': 1,
          'loops': [
            {
              'videoId': 'BOTHLOOP111',
              'loop': 'Apply Scorch and Jolt targets for Devour.',
              'kind': 'quoted',
              'flags': <String>[],
            },
          ],
        }),
      );
      final profile = buildSynergyProfile(
        input: const BuildSynergyProfileInput(
          matrixLoop: 'Spread Scorch across rooms.',
          sourceUrl: 'https://youtube.com/shorts/BOTHLOOP111',
        ),
        coverage: bundledCoverage,
        buildLoops: loops,
      );

      expect(profile.tagFor('Scorch')?.origin, SynergyTagOrigin.matrixLoop);
      expect(profile.tagFor('Jolt')?.origin, SynergyTagOrigin.quotedLoop);
      expect(profile.tagFor('Devour')?.origin, SynergyTagOrigin.quotedLoop);
    });
  });

  group('negative and fail-closed conditions', () {
    test('no loop from either source and no does/note emits zero loop tags', () {
      final profile = buildSynergyProfile(
        input: const BuildSynergyProfileInput(
          subclassKey: 'solar',
          subclassKit: SubclassKit(
            name: 'Solar',
            superAbility: 'Well of Radiance',
            grenade: 'Fusion Grenade',
            classAbility: 'Healing Rift',
          ),
          modHashes: [4081595582],
          artifactPerkNames: ['Shieldcrush'],
        ),
        coverage: bundledCoverage,
        buildLoops: bundledLoops,
      );

      expect(profile.isNotEmpty, isTrue);
      final loopTags =
          profile.tags.where((t) => t.origin.isLoopOrigin).toList();
      expect(loopTags, isEmpty);
      expect(
        profile.tags.every((t) => t.origin == SynergyTagOrigin.kit),
        isTrue,
      );
      expect(profile.hasTag('Solar'), isTrue);
      expect(profile.hasTag('Heal'), isTrue);
      expect(profile.hasTag('Void Overshield'), isTrue);

      final emptyBuild = buildSynergyProfile(
        input: const BuildSynergyProfileInput(),
        coverage: bundledCoverage,
        buildLoops: bundledLoops,
      );
      expect(emptyBuild.isEmpty, isTrue);
    });

    test('non-matching video ID gets no job-loop tags', () {
      final profile = buildSynergyProfile(
        input: const BuildSynergyProfileInput(
          sourceUrl: 'https://www.youtube.com/watch?v=NO_MATCH_99',
          subclassKey: 'void',
        ),
        coverage: bundledCoverage,
        buildLoops: bundledLoops,
      );

      final jobTags = profile.tags
          .where(
            (t) =>
                t.origin == SynergyTagOrigin.quotedLoop ||
                t.origin == SynergyTagOrigin.inferredLoop,
          )
          .toList();
      expect(jobTags, isEmpty);
      expect(profile.tagFor('Void')?.origin, SynergyTagOrigin.kit);
    });

    test('fails closed to empty profile when coverage table is unavailable', () {
      final noCoverage = buildSynergyProfile(
        input: const BuildSynergyProfileInput(
          matrixLoop: 'Apply Scorch and Heal allies.',
          sourceUrl: 'https://www.youtube.com/watch?v=hUYGgtZImNM',
          subclassKey: 'solar',
        ),
        coverage: SynergyCoverageLoadResult.unavailable('missing asset'),
        buildLoops: bundledLoops,
      );

      expect(noCoverage.isEmpty, isTrue);
      expect(noCoverage.length, 0);
    });

    test('fails closed to empty profile when build-loops index is unavailable', () {
      final noLoops = buildSynergyProfile(
        input: const BuildSynergyProfileInput(
          matrixLoop: 'Apply Scorch and Heal allies.',
          sourceUrl: 'https://www.youtube.com/watch?v=hUYGgtZImNM',
          subclassKey: 'solar',
        ),
        coverage: bundledCoverage,
        buildLoops: BuildLoopsLoadResult.unavailable('missing loops'),
      );

      expect(noLoops.isEmpty, isTrue);
      expect(noLoops.weightOf('Scorch'), 0);
    });
  });
}

String _repoPath(String relative) => '../../../$relative';
