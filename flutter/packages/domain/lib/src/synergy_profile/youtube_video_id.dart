import '../synergy_assets/build_loops.dart';

const Set<String> _kYoutubeHosts = <String>{
  'youtube.com',
  'www.youtube.com',
  'm.youtube.com',
  'music.youtube.com',
};

const Set<String> _kYoutubeShortHosts = <String>{
  'youtu.be',
  'www.youtu.be',
};

/// Extracts an 11-character YouTube video ID from a source URL, or null.
///
/// Supports `youtube.com/watch?v=`, `youtu.be/`, and `youtube.com/shorts/`.
/// Pure URL parsing only — never builds file paths or opens network sockets.
String? extractYoutubeVideoId(String? sourceUrl) {
  final raw = sourceUrl?.trim();
  if (raw == null || raw.isEmpty) return null;

  final uri = Uri.tryParse(raw);
  if (uri == null || !uri.hasScheme) return null;
  final scheme = uri.scheme.toLowerCase();
  if (scheme != 'http' && scheme != 'https') return null;

  final domain = uri.host.toLowerCase();
  final segments = [
    for (final s in uri.pathSegments)
      if (s.isNotEmpty) s,
  ];

  String? candidate;
  if (_kYoutubeShortHosts.contains(domain)) {
    if (segments.length == 1) candidate = segments.first;
  } else if (_kYoutubeHosts.contains(domain)) {
    if (segments.length == 1 && segments.first.toLowerCase() == 'watch') {
      candidate = uri.queryParameters['v'];
    } else if (segments.length == 2 &&
        segments.first.toLowerCase() == 'shorts') {
      candidate = segments[1];
    }
  }

  if (candidate == null) return null;
  final trimmed = candidate.trim();
  return kYoutubeVideoIdPattern.hasMatch(trimmed) ? trimmed : null;
}
