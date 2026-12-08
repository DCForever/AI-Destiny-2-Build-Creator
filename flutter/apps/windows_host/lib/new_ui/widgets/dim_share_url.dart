/// DIM share URL allowlist for new-UI detail actions.
///
/// Returns the parsed [Uri] only when [raw] (after trim) is `https` with no
/// userinfo and host exactly `dim.gg` (case-insensitive). Lookalikes,
/// `http://`, other schemes, and trailing-dot hosts are refused.
Uri? allowedDimShareUri(String? raw) {
  final trimmed = (raw ?? '').trim();
  if (trimmed.isEmpty) return null;
  final uri = Uri.tryParse(trimmed);
  if (uri == null) return null;
  if (uri.scheme.toLowerCase() != 'https') return null;
  if (uri.userInfo.isNotEmpty) return null;
  final host = uri.host.toLowerCase();
  if (host != 'dim.gg') return null;
  return uri;
}
