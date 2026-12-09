/// Stable item identity for same-build comparison (hash preferred, else name).
///
/// Mods are never compared here — callers omit them from match fingerprints.
class WornItemIdentity {
  const WornItemIdentity({this.itemHash, this.name});

  final int? itemHash;
  final String? name;

  bool get isEmpty {
    final hash = itemHash;
    final n = (name ?? '').trim();
    return (hash == null || hash == 0) && n.isEmpty;
  }

  /// Case-folded name, or `hash:<id>` when only a hash is known.
  String get matchKey {
    final n = (name ?? '').trim().toLowerCase();
    if (n.isNotEmpty) return n;
    final hash = itemHash;
    if (hash != null && hash != 0) return 'hash:$hash';
    return '';
  }

  bool matches(WornItemIdentity other) {
    if (isEmpty && other.isEmpty) return true;
    if (isEmpty || other.isEmpty) return false;
    final a = itemHash;
    final b = other.itemHash;
    if (a != null && a != 0 && b != null && b != 0) {
      return a == b;
    }
    final na = (name ?? '').trim().toLowerCase();
    final nb = (other.name ?? '').trim().toLowerCase();
    if (na.isNotEmpty && nb.isNotEmpty) return na == nb;
    return false;
  }

  Map<String, dynamic> toJson() => <String, dynamic>{
        if (itemHash != null) 'itemHash': itemHash,
        if (name != null && name!.trim().isNotEmpty) 'name': name!.trim(),
      };

  factory WornItemIdentity.fromJson(Map<String, dynamic> json) {
    final hashRaw = json['itemHash'];
    return WornItemIdentity(
      itemHash: hashRaw is int
          ? hashRaw
          : hashRaw is num
              ? hashRaw.toInt()
              : null,
      name: (json['name'] as String?)?.trim(),
    );
  }

  factory WornItemIdentity.fromName(String? name) {
    final n = (name ?? '').trim();
    return WornItemIdentity(name: n.isEmpty ? null : n);
  }
}
