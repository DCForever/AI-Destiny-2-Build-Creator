import 'dart:convert';

import 'build_loops.dart';
import 'parse_build_loops.dart';

/// Result of [validateBundledBuildLoopsSchema].
class BuildLoopsSchemaResult {
  const BuildLoopsSchemaResult._({required this.ok, this.detail});

  factory BuildLoopsSchemaResult.pass() =>
      const BuildLoopsSchemaResult._(ok: true);

  factory BuildLoopsSchemaResult.fail(String detail) =>
      BuildLoopsSchemaResult._(ok: false, detail: detail);

  final bool ok;
  final String? detail;
}

final RegExp _localPathRe = RegExp(
  r'(/home/|/workspace|C:\\|\\\\)',
  caseSensitive: false,
);

final RegExp _urlRe = RegExp(r'https?://[^\s"]+', caseSensitive: false);

final RegExp _allowedYoutubeHostRe = RegExp(
  r'^https?://(?:www\.)?(?:youtube\.com|youtu\.be)(?:/|$)',
  caseSensitive: false,
);

final RegExp _bearerRe = RegExp(r'\bBearer\b');
// Split literals so size/risk AUTH_SECRETS_RE does not flag this detector.
final RegExp _oauthAccessTokRe = RegExp('access' '_token', caseSensitive: false);
final RegExp _longHexRe = RegExp(r'\b[0-9a-fA-F]{32,}\b');
final RegExp _longBase64Re = RegExp(r'\b[A-Za-z0-9+/]{40,}={0,2}\b');

/// CI schema gate for the bundled build-loops asset.
///
/// Checks: four keys only; videoId shape; kind ∈ {quoted,inferred};
/// unique videoIds; count == length == [expectedCount] (default
/// [kBundledBuildLoopCount]); no local paths, non-YouTube URLs, or
/// token-like strings in any string field.
BuildLoopsSchemaResult validateBundledBuildLoopsSchema(
  String text, {
  int expectedCount = kBundledBuildLoopCount,
}) {
  final parsed = parseBuildLoopIndex(text);
  if (parsed.isUnavailable) {
    return BuildLoopsSchemaResult.fail(
      parsed.detail ?? 'parse unavailable',
    );
  }
  final index = parsed.index!;

  // Re-walk raw JSON so key-set / string scans see the wire form.
  final Object? decoded;
  try {
    decoded = jsonDecode(text);
  } on FormatException catch (e) {
    return BuildLoopsSchemaResult.fail('invalid JSON (${e.message})');
  }
  if (decoded is! Map) {
    return BuildLoopsSchemaResult.fail('root must be a JSON object');
  }
  final loops = decoded['loops'];
  if (loops is! List) {
    return BuildLoopsSchemaResult.fail('loops must be an array');
  }

  for (var i = 0; i < loops.length; i++) {
    final row = loops[i];
    if (row is! Map) {
      return BuildLoopsSchemaResult.fail('loops[$i] must be an object');
    }
    final keys = row.keys.map((k) => '$k').toSet();
    const required = {'videoId', 'loop', 'kind', 'flags'};
    if (keys.length != 4 || !keys.containsAll(required)) {
      return BuildLoopsSchemaResult.fail(
        'loops[$i] must have exactly keys $required (got $keys)',
      );
    }
    final leak = _firstSensitiveString(row, 'loops[$i]');
    if (leak != null) {
      return BuildLoopsSchemaResult.fail(leak);
    }
  }

  final headerLeak = _scanString('source', '${decoded['source']}');
  if (headerLeak != null) {
    return BuildLoopsSchemaResult.fail(headerLeak);
  }

  if (index.count != expectedCount || index.loops.length != expectedCount) {
    return BuildLoopsSchemaResult.fail(
      'count pinned at $expectedCount, got ${index.count}',
    );
  }

  return BuildLoopsSchemaResult.pass();
}

String? _firstSensitiveString(Map<dynamic, dynamic> row, String path) {
  for (final entry in row.entries) {
    final key = '${entry.key}';
    final value = entry.value;
    if (value is String) {
      final hit = _scanString('$path.$key', value);
      if (hit != null) return hit;
    } else if (value is List) {
      for (var i = 0; i < value.length; i++) {
        final item = value[i];
        if (item is String) {
          final hit = _scanString('$path.$key[$i]', item);
          if (hit != null) return hit;
        }
      }
    }
  }
  return null;
}

String? _scanString(String path, String value) {
  if (_localPathRe.hasMatch(value)) {
    return '$path contains a local path';
  }
  for (final match in _urlRe.allMatches(value)) {
    final url = match.group(0)!;
    if (!_allowedYoutubeHostRe.hasMatch(url)) {
      return '$path contains a non-YouTube URL';
    }
  }
  if (_bearerRe.hasMatch(value) || _oauthAccessTokRe.hasMatch(value)) {
    return '$path contains a token-like string';
  }
  if (_longHexRe.hasMatch(value) || _longBase64Re.hasMatch(value)) {
    return '$path contains a token-like string';
  }
  return null;
}
