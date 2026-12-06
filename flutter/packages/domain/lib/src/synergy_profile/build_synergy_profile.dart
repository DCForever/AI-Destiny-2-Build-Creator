import '../synergy_assets/build_loops.dart';
import '../synergy_assets/parse_build_loops.dart';
import '../synergy_assets/parse_synergy_coverage.dart';
import 'synergy_profile.dart';
import 'synergy_tag_index.dart';
import 'youtube_video_id.dart';

/// Build an in-memory [BuildSynergyProfile] from matrix, kit, and loop inputs.
///
/// Deterministic, case-insensitive, pure Dart (no AI, no network, no file I/O).
/// Fails closed with an empty profile if [coverage] or [buildLoops] is
/// unavailable.
BuildSynergyProfile buildSynergyProfile({
  required BuildSynergyProfileInput input,
  required SynergyCoverageLoadResult coverage,
  required BuildLoopsLoadResult buildLoops,
}) {
  if (coverage.isUnavailable || buildLoops.isUnavailable) {
    return const BuildSynergyProfile.empty();
  }
  final matcher = SynergyTagIndex(coverage.table!);
  final winners = <String, SynergyProfileTag>{};

  void record(String canonicalTag, SynergyTagOrigin origin) {
    final key = canonicalTag.toLowerCase();
    final weight = kSynergyOriginWeights[origin]!;
    final existing = winners[key];
    if (existing == null ||
        weight > existing.weight ||
        (weight == existing.weight && origin.index < existing.origin.index)) {
      winners[key] = SynergyProfileTag(
        tag: canonicalTag,
        origin: origin,
        weight: weight,
      );
    }
  }

  // 1. Matrix loop (highest priority loop source).
  final matrixLoopTags = <String>{};
  final matrixLoopText = input.matrixLoop?.trim();
  if (matrixLoopText != null && matrixLoopText.isNotEmpty) {
    for (final tag in matcher.matchText(matrixLoopText)) {
      matrixLoopTags.add(tag.toLowerCase());
      record(tag, SynergyTagOrigin.matrixLoop);
    }
  }

  // 2. BuildLoopIndex loop matched by YouTube video ID.
  // When both exist, matrix_loop wins and job loop fills only missing tags.
  final videoId = extractYoutubeVideoId(input.sourceUrl);
  if (videoId != null) {
    final entry = buildLoops.index!.lookup(videoId);
    if (entry != null) {
      final jobOrigin = entry.kind == BuildLoopKind.quoted
          ? SynergyTagOrigin.quotedLoop
          : SynergyTagOrigin.inferredLoop;
      for (final tag in matcher.matchText(entry.loop)) {
        if (matrixLoopTags.contains(tag.toLowerCase())) continue;
        record(tag, jobOrigin);
      }
    }
  }

  // 3. Matrix does / note fields.
  final doesText = input.does?.trim();
  if (doesText != null && doesText.isNotEmpty) {
    for (final tag in matcher.matchText(doesText)) {
      record(tag, SynergyTagOrigin.does);
    }
  }
  final noteText = input.note?.trim();
  if (noteText != null && noteText.isNotEmpty) {
    for (final tag in matcher.matchText(noteText)) {
      record(tag, SynergyTagOrigin.note);
    }
  }

  // 4. Build model kit inputs (subclass, exotic, mods, perks, artifact perks).
  for (final tag in matcher.matchKit(input)) {
    record(tag, SynergyTagOrigin.kit);
  }

  final sorted = winners.values.toList()
    ..sort((a, b) {
      final byWeight = b.weight.compareTo(a.weight);
      if (byWeight != 0) return byWeight;
      final byOrigin = a.origin.index.compareTo(b.origin.index);
      if (byOrigin != 0) return byOrigin;
      return a.tag.toLowerCase().compareTo(b.tag.toLowerCase());
    });
  return BuildSynergyProfile(sorted);
}
