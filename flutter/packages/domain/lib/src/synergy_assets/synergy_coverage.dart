/// Coverage grade for a static synergy table row.
enum SynergyCoverageGrade {
  none('none'),
  weak('weak'),
  strong('strong');

  const SynergyCoverageGrade(this.wireName);
  final String wireName;

  static SynergyCoverageGrade? tryParse(String raw) {
    final wire = raw.trim().toLowerCase();
    for (final v in SynergyCoverageGrade.values) {
      if (v.wireName == wire) return v;
    }
    return null;
  }
}

/// One row of the static synergy coverage CSV.
class SynergyRow {
  const SynergyRow({
    required this.category,
    required this.itemName,
    required this.itemHash,
    required this.source,
    required this.description,
    required this.verbs,
    required this.elements,
    required this.resources,
    required this.abilities,
    required this.weapons,
    required this.weaponTypes,
    required this.stats,
    required this.originTraits,
    required this.champions,
    required this.conditions,
    required this.grade,
    required this.ruleMatched,
  });

  final String category;
  final String itemName;
  final int itemHash;
  final String source;
  final String description;
  final List<String> verbs;
  final List<String> elements;
  final List<String> resources;
  final List<String> abilities;
  final List<String> weapons;
  final List<String> weaponTypes;
  final List<String> stats;
  final List<String> originTraits;
  final List<String> champions;
  final List<String> conditions;
  final SynergyCoverageGrade grade;
  final String ruleMatched;
}

/// Parsed static synergy coverage table (immutable).
class SynergyTable {
  SynergyTable(List<SynergyRow> rows)
      : rows = List<SynergyRow>.unmodifiable(rows);

  final List<SynergyRow> rows;

  int get length => rows.length;
}

/// Expected data-row count of the bundled coverage CSV (header excluded).
const int kBundledSynergyCoverageRowCount = 2549;

/// Flutter asset key for the bundled coverage CSV (windows_host).
const String kSynergyCoverageTableAssetKey =
    'assets/synergy/coverage-table.csv';

/// Required CSV header columns in order.
const List<String> kSynergyCoverageCsvColumns = <String>[
  'category',
  'item_name',
  'item_hash',
  'source',
  'description',
  'verbs',
  'elements',
  'resources',
  'abilities',
  'weapons',
  'weapon_types',
  'stats',
  'origin_traits',
  'champions',
  'conditions',
  'grade',
  'rule_matched',
];
