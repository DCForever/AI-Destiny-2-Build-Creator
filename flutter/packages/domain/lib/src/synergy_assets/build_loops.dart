/// Provenance of a build-loop string relative to the source video.
enum BuildLoopKind {
  quoted('quoted'),
  inferred('inferred');

  const BuildLoopKind(this.wireName);
  final String wireName;

  /// Parses [raw]; unknown values return null (caller fails closed).
  static BuildLoopKind? tryParse(String raw) {
    final wire = raw.trim().toLowerCase();
    for (final v in BuildLoopKind.values) {
      if (v.wireName == wire) return v;
    }
    return null;
  }
}

/// One per-video build loop entry.
class BuildLoopEntry {
  const BuildLoopEntry({
    required this.videoId,
    required this.loop,
    required this.kind,
    required this.flags,
  });

  final String videoId;
  final String loop;
  final BuildLoopKind kind;
  final List<String> flags;
}

/// Indexed build-loop catalog (lookup by YouTube [videoId]).
class BuildLoopIndex {
  BuildLoopIndex._({
    required this.source,
    required this.count,
    required this.loops,
    required Map<String, BuildLoopEntry> byVideoId,
  }) : _byVideoId = byVideoId;

  factory BuildLoopIndex.fromEntries({
    required String source,
    required List<BuildLoopEntry> loops,
  }) {
    final map = <String, BuildLoopEntry>{};
    for (final entry in loops) {
      map[entry.videoId] = entry;
    }
    return BuildLoopIndex._(
      source: source,
      count: loops.length,
      loops: List<BuildLoopEntry>.unmodifiable(loops),
      byVideoId: Map<String, BuildLoopEntry>.unmodifiable(map),
    );
  }

  final String source;
  final int count;
  final List<BuildLoopEntry> loops;
  final Map<String, BuildLoopEntry> _byVideoId;

  BuildLoopEntry? lookup(String videoId) => _byVideoId[videoId];

  bool containsVideoId(String videoId) => _byVideoId.containsKey(videoId);
}

/// Expected loop count of the bundled build-loops.json.
const int kBundledBuildLoopCount = 911;

/// Flutter asset key for the bundled build-loops JSON (windows_host).
const String kSynergyBuildLoopsAssetKey = 'assets/synergy/build-loops.json';

/// YouTube video id shape used by the bundled asset schema.
final RegExp kYoutubeVideoIdPattern = RegExp(r'^[A-Za-z0-9_-]{11}$');
