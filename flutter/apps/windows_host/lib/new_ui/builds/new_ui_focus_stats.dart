import '../../builds_mock/builds_mock_models.dart';

/// Daniel Dec 7, 2026 3:58 PM PT: "Use the top 3 stats as focus chips".
///
/// No target field exists on the matrix — rank by value descending. Ties break
/// by [kMockStatOrder] (Health → Melee → Grenade → Super → Class → Weapons).
List<MockStatTotal> selectNewUiFocusStats(
  Iterable<MockStatTotal> stats, {
  int limit = 3,
}) {
  if (limit <= 0) return const [];
  final byId = <MockStatId, MockStatTotal>{};
  for (final s in stats) {
    byId[s.id] = s;
  }
  final ranked = <MockStatTotal>[
    for (final id in kMockStatOrder)
      if (byId.containsKey(id)) byId[id]!,
  ];
  ranked.sort((a, b) {
    final byValue = b.value.compareTo(a.value);
    if (byValue != 0) return byValue;
    return kMockStatOrder.indexOf(a.id).compareTo(kMockStatOrder.indexOf(b.id));
  });
  if (ranked.length <= limit) return List<MockStatTotal>.unmodifiable(ranked);
  return List<MockStatTotal>.unmodifiable(ranked.take(limit));
}

/// Stats run 0–200; 100+ unlocks the secondary bonus marker on focus chips.
bool newUiStatShows100Plus(int value) => value >= 100;
