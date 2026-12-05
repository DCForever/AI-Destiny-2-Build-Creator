import 'dart:convert';

import 'build_loops.dart';

/// Soft upper bound for build-loops JSON (2 MiB).
const int kBuildLoopsJsonMaxBytes = 2 * 1024 * 1024;

/// Fail-closed outcome for [parseBuildLoopIndex].
///
/// Callers treat [isUnavailable] as synergy-off (no throw escapes).
class BuildLoopsLoadResult {
  BuildLoopsLoadResult._({this.index, this.detail});

  factory BuildLoopsLoadResult.ok(BuildLoopIndex index) {
    return BuildLoopsLoadResult._(index: index);
  }

  factory BuildLoopsLoadResult.unavailable([String detail = '']) {
    return BuildLoopsLoadResult._(detail: detail);
  }

  final BuildLoopIndex? index;
  final String? detail;

  bool get isOk => index != null;
  bool get isUnavailable => index == null;
}

/// Parse build-loops JSON [text] into a [BuildLoopIndex].
///
/// Pure: no filesystem or network. Fail closed on malformed / truncated /
/// empty / schema-invalid input — returns [BuildLoopsLoadResult.unavailable]
/// and never throws to callers.
///
/// Unknown [BuildLoopKind] wires, invalid `videoId` shapes, duplicate
/// `videoId`s, and rows with missing or extra keys (anything other than the
/// 4 schema keys) reject the whole index as [BuildLoopsLoadResult.unavailable]
/// (fail closed; no row dropping or coercion).
BuildLoopsLoadResult parseBuildLoopIndex(
  String text, {
  int maxBytes = kBuildLoopsJsonMaxBytes,
}) {
  try {
    return _parseBuildLoopIndex(text, maxBytes: maxBytes);
  } catch (_) {
    return BuildLoopsLoadResult.unavailable('unexpected parse failure');
  }
}

BuildLoopsLoadResult _parseBuildLoopIndex(
  String text, {
  required int maxBytes,
}) {
  if (maxBytes < 1) {
    return BuildLoopsLoadResult.unavailable('invalid size cap');
  }
  final byteLength = utf8.encode(text).length;
  if (byteLength > maxBytes) {
    return BuildLoopsLoadResult.unavailable(
      'file exceeds size limit ($byteLength > $maxBytes bytes)',
    );
  }
  if (text.trim().isEmpty) {
    return BuildLoopsLoadResult.unavailable('file is empty');
  }

  final Object? decoded;
  try {
    decoded = jsonDecode(text);
  } on FormatException catch (e) {
    return BuildLoopsLoadResult.unavailable('invalid JSON (${e.message})');
  }

  if (decoded is! Map) {
    return BuildLoopsLoadResult.unavailable('root must be a JSON object');
  }
  final root = Map<String, Object?>.from(
    decoded.map((k, v) => MapEntry('$k', v)),
  );

  final source = root['source'];
  if (source is! String || source.trim().isEmpty) {
    return BuildLoopsLoadResult.unavailable('source must be a non-empty string');
  }

  final countRaw = root['count'];
  if (countRaw is! int) {
    return BuildLoopsLoadResult.unavailable('count must be an integer');
  }

  final loopsRaw = root['loops'];
  if (loopsRaw is! List) {
    return BuildLoopsLoadResult.unavailable('loops must be an array');
  }
  if (loopsRaw.isEmpty) {
    return BuildLoopsLoadResult.unavailable('loops array is empty');
  }
  if (countRaw != loopsRaw.length) {
    return BuildLoopsLoadResult.unavailable(
      'count ($countRaw) does not match loops length (${loopsRaw.length})',
    );
  }

  final entries = <BuildLoopEntry>[];
  final seen = <String>{};
  for (var i = 0; i < loopsRaw.length; i++) {
    final entry = _parseEntry(loopsRaw[i], i);
    if (entry == null) {
      return BuildLoopsLoadResult.unavailable('loops[$i] is malformed');
    }
    if (!seen.add(entry.videoId)) {
      return BuildLoopsLoadResult.unavailable(
        'duplicate videoId "${entry.videoId}"',
      );
    }
    entries.add(entry);
  }

  return BuildLoopsLoadResult.ok(
    BuildLoopIndex.fromEntries(source: source, loops: entries),
  );
}

BuildLoopEntry? _parseEntry(Object? raw, int index) {
  if (raw is! Map) return null;
  final map = Map<String, Object?>.from(
    raw.map((k, v) => MapEntry('$k', v)),
  );
  if (map.length != 4) return null;
  for (final key in const ['videoId', 'loop', 'kind', 'flags']) {
    if (!map.containsKey(key)) return null;
  }

  final videoId = map['videoId'];
  if (videoId is! String || !kYoutubeVideoIdPattern.hasMatch(videoId)) {
    return null;
  }

  final loop = map['loop'];
  if (loop is! String) return null;
  final trimmedLoop = loop.trim();
  if (trimmedLoop.isEmpty) return null;
  if (trimmedLoop.toLowerCase() == 'none') return null;

  final kindRaw = map['kind'];
  if (kindRaw is! String) return null;
  final kind = BuildLoopKind.tryParse(kindRaw);
  if (kind == null) return null;

  final flagsRaw = map['flags'];
  if (flagsRaw is! List) return null;
  final flags = <String>[];
  for (final f in flagsRaw) {
    if (f is! String) return null;
    flags.add(f);
  }

  return BuildLoopEntry(
    videoId: videoId,
    loop: trimmedLoop,
    kind: kind,
    flags: List<String>.unmodifiable(flags),
  );
}
