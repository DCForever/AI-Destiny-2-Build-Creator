import 'solipsism_flag.dart';
import 'warlock_matrix_build.dart';

/// Parses a decoded matrix object into read-only build rows.
///
/// Includes exotic-armor `builds` and `overflow_builds`, weapon-cell lists, and
/// Solipsism perk-combo `builds`. Skips `removed_builds` and empty status cells.
List<WarlockMatrixBuild> parseWarlockMatrix(Object? decoded) {
  if (decoded is! Map) {
    throw const FormatException('Warlock matrix root must be a JSON object');
  }
  final exotics = decoded['exotics'];
  if (exotics is! Map) {
    throw const FormatException('Warlock matrix is missing an exotics object');
  }
  final builds = <WarlockMatrixBuild>[];
  for (final entry in exotics.entries) {
    _appendExotic(builds, '${entry.key}', entry.value);
  }
  _appendWeaponCells(builds, decoded['weapons']);
  return List<WarlockMatrixBuild>.unmodifiable(builds);
}

void _appendExotic(
  List<WarlockMatrixBuild> builds,
  String exoticName,
  Object? node,
) {
  if (node is! Map) return;
  for (final entry in node.entries) {
    final subclassKey = '${entry.key}';
    if (!warlockMatrixSubclassKeys.contains(subclassKey)) continue;
    _appendSubclass(builds, exoticName, subclassKey, entry.value);
  }
  _appendComboTable(builds, exoticName, node['combos']);
}

void _appendWeaponCells(List<WarlockMatrixBuild> builds, Object? weapons) {
  if (weapons is! Map) return;
  final cells = weapons['cells'];
  if (cells is! Map) return;
  for (final entry in cells.entries) {
    _appendWeapon(builds, '${entry.key}', entry.value);
  }
}

void _appendWeapon(
  List<WarlockMatrixBuild> builds,
  String exoticName,
  Object? node,
) {
  if (node is! Map) return;
  for (final entry in node.entries) {
    final subclassKey = '${entry.key}';
    if (!warlockMatrixSubclassKeys.contains(subclassKey)) continue;
    _appendList(
      builds,
      exoticName,
      subclassKey,
      entry.value,
      isWeaponExotic: true,
    );
  }
}

void _appendComboTable(
  List<WarlockMatrixBuild> builds,
  String exoticName,
  Object? combos,
) {
  if (combos is! Map) return;
  final table = combos['combos'];
  if (table is! Map) return;
  for (final entry in table.entries) {
    final row = entry.value;
    if (row is! Map) continue;
    _appendComboList(builds, exoticName, row['builds']);
  }
}

void _appendComboList(
  List<WarlockMatrixBuild> builds,
  String exoticName,
  Object? raw,
) {
  if (raw is! List) return;
  for (final item in raw) {
    if (item is! Map) continue;
    final build = _buildFromMap(
      exoticName,
      _comboSubclass(item),
      item,
    );
    if (build != null) builds.add(build);
  }
}

String _comboSubclass(Map<dynamic, dynamic> item) {
  final raw = item['subclass'];
  if (raw is! String) return '';
  final trimmed = raw.trim();
  if (trimmed.isEmpty) return '';
  final key = trimmed.toLowerCase();
  if (warlockMatrixSubclassKeys.contains(key)) return key;
  return trimmed;
}

void _appendSubclass(
  List<WarlockMatrixBuild> builds,
  String exoticName,
  String subclassKey,
  Object? node,
) {
  if (node is! Map) return;
  _appendList(builds, exoticName, subclassKey, node['builds']);
  _appendList(builds, exoticName, subclassKey, node['overflow_builds']);
}

void _appendList(
  List<WarlockMatrixBuild> builds,
  String exoticName,
  String subclassKey,
  Object? raw, {
  bool isWeaponExotic = false,
}) {
  if (raw is! List) return;
  for (final item in raw) {
    final build = _buildFromMap(
      exoticName,
      subclassKey,
      item,
      isWeaponExotic: isWeaponExotic,
    );
    if (build != null) builds.add(build);
  }
}

WarlockMatrixBuild? _buildFromMap(
  String exoticName,
  String subclassKey,
  Object? item, {
  bool isWeaponExotic = false,
}) {
  if (item is! Map) return null;
  final title = _trimmedString(item['name']) ?? 'Untitled build';
  return WarlockMatrixBuild(
    exoticName: exoticName,
    subclassKey: subclassKey,
    name: title,
    buildId: _buildId(item['build_id']),
    possibleReplacementFor: _buildId(item['possible_replacement_for']),
    creator: _trimmedString(item['creator']),
    dimLink: _trimmedString(item['dim']),
    armorSetProposal: _trimmedString(item['armor_set_proposal']),
    armorSetReason: _trimmedString(item['armor_set_reason']),
    loop: _trimmedString(item['loop']),
    does: _trimmedString(item['does']),
    note: _trimmedString(item['note']),
    youtubeUrl: _trimmedString(item['youtube']),
    aspectNames: _stringList(item['aspectNames'] ?? item['aspects']),
    fragmentNames: _stringList(item['fragmentNames'] ?? item['fragments']),
    modNames: _stringList(item['modNames'] ?? item['mods']),
    creatorClaims: _creatorClaims(item['creator_claims']),
    isWeaponExotic: isWeaponExotic,
  );
}

String? _buildId(Object? value) {
  final id = _trimmedString(value);
  if (id == null || !RegExp(r'^wlk-\d{4}$').hasMatch(id)) return null;
  return id;
}

String? _trimmedString(Object? value) {
  if (value is! String) return null;
  final trimmed = value.trim();
  return trimmed.isEmpty ? null : trimmed;
}

List<String> _stringList(Object? value) {
  if (value is! List) return const [];
  return [
    for (final n in value)
      if (n.toString().trim().isNotEmpty) n.toString().trim(),
  ];
}

/// Lenient `creator_claims` parse: non-list → empty; non-map items skipped.
List<CreatorClaim> _creatorClaims(Object? value) {
  if (value is! List) return const [];
  final claims = <CreatorClaim>[
    for (final item in value)
      if (item is Map) _claimFromMap(item),
  ];
  return List<CreatorClaim>.unmodifiable(claims);
}

CreatorClaim _claimFromMap(Map<dynamic, dynamic> item) {
  return CreatorClaim(
    text: _claimString(item['text']),
    date: _claimString(item['date']),
    activity: _claimString(item['activity']),
    metricType: _claimString(item['metric_type']),
    value: _claimString(item['value']),
    unit: _claimString(item['unit']),
    quote: _claimString(item['quote']),
    videoUrl: _claimString(item['video_url']),
  );
}

/// Claim fields stay strings; non-strings and blanks become `''` (activity OK).
String _claimString(Object? value) {
  if (value is! String) return '';
  return value.trim();
}
