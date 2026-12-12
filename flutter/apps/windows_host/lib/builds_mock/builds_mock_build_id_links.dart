import 'builds_mock_models.dart';

/// Deterministic navigation index for matrix build identifiers.
///
/// Matrix IDs can occur on multiple rows. Exotic-armor filings are preferred;
/// otherwise the first row in file order remains the target.
class MockBuildIdLinks {
  const MockBuildIdLinks({
    this.rowIdByBuildId = const {},
    this.replacementBuildIdsByTarget = const {},
  });

  factory MockBuildIdLinks.fromBuilds(List<MockBuild> builds) {
    final rowIdByBuildId = <String, String>{};
    final preferredArmor = <String, bool>{};
    final replacementIds = <String, List<String>>{};
    final seenReplacementIds = <String, Set<String>>{};

    for (final build in builds) {
      final buildId = build.buildId?.trim() ?? '';
      if (buildId.isNotEmpty) {
        final isArmor = build.exoticArmor.trim().isNotEmpty;
        if (!rowIdByBuildId.containsKey(buildId) ||
            (isArmor && preferredArmor[buildId] != true)) {
          rowIdByBuildId[buildId] = build.id;
          preferredArmor[buildId] = isArmor;
        }
      }

      final targetId = build.possibleReplacementFor?.trim() ?? '';
      if (targetId.isEmpty || buildId.isEmpty) continue;
      final seen = seenReplacementIds.putIfAbsent(targetId, () => <String>{});
      if (seen.add(buildId)) {
        replacementIds.putIfAbsent(targetId, () => <String>[]).add(buildId);
      }
    }

    return MockBuildIdLinks(
      rowIdByBuildId: Map<String, String>.unmodifiable(rowIdByBuildId),
      replacementBuildIdsByTarget: Map<String, List<String>>.unmodifiable({
        for (final entry in replacementIds.entries)
          entry.key: List<String>.unmodifiable(entry.value),
      }),
    );
  }

  final Map<String, String> rowIdByBuildId;
  final Map<String, List<String>> replacementBuildIdsByTarget;

  String? rowIdFor(String? buildId) {
    final normalized = buildId?.trim() ?? '';
    return normalized.isEmpty ? null : rowIdByBuildId[normalized];
  }

  List<String> replacementsFor(String? buildId) {
    final normalized = buildId?.trim() ?? '';
    return normalized.isEmpty
        ? const []
        : replacementBuildIdsByTarget[normalized] ?? const [];
  }
}
