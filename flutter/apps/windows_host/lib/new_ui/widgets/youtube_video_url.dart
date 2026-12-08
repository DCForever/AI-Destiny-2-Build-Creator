/// YouTube video URL allowlist for new-UI Creator claims.
///
/// Accepts only `https://` URLs whose host is exactly `youtube.com`,
/// `www.youtube.com`, or `youtu.be`. Lookalike hosts and `http://` are refused.
bool isAllowedYoutubeVideoUrl(String? raw) {
  final trimmed = (raw ?? '').trim();
  if (trimmed.isEmpty) return false;
  final uri = Uri.tryParse(trimmed);
  if (uri == null) return false;
  if (uri.scheme.toLowerCase() != 'https') return false;
  if (uri.userInfo.isNotEmpty) return false;
  final host = uri.host.toLowerCase();
  return host == 'youtube.com' ||
      host == 'www.youtube.com' ||
      host == 'youtu.be';
}
