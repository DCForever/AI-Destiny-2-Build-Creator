# Creator-loadout optimizer benchmark (DBD-35)

## Snapshot (network, once)

```bash
# From monorepo root. Uses public Bungie Manifest JSON (no API key).
node scripts/benchmark/snapshot-creator-targets.mjs
```

Writes `flutter/packages/domain/test/fixtures/benchmark/creator_targets.json`.
Do **not** run from CI.

## Offline harness (CI)

```bash
cd flutter/packages/domain
dart test test/creator_benchmark_test.dart test/creator_benchmark_goldens_test.dart
CREATOR_BENCHMARK_OUT=build/benchmark dart run bin/creator_optimizer_benchmark.dart
```

Uses deterministic **synthetic near-miss pools** + exhaustive oracle + graded
score in `[0,1]`. CI uploads artifact `creator-optimizer-benchmark`.

### Graded score

```
graded = hardGate * (0.65 * closeness + 0.35 * rankComponent)
hardGate = 1 iff exotic + setGoals + statConstraints hold on top-1
closeness = obj(optTop) / obj(oracleBest)   # priority-weighted
rankComponent = (N - r + 1) / N if oracle-best at rank r in top-N else 0
```

`ArmorOptimizeRankingMode.synergy` implements DBD-42 Rank-by-synergy (fail-closed
to standard when no profile/tags). Synthetic off-vs-on report (committed):

```bash
cd flutter/packages/domain
CREATOR_BENCHMARK_OUT=../../docs/benchmark \
  dart run bin/creator_optimizer_benchmark.dart --compare-synergy
```

Writes `docs/benchmark/synergy-off-vs-on.{json,md}` (aggregates only).

## Optional real inventory (never CI, never commit)

```bash
CREATOR_BENCHMARK_INVENTORY=/path/to/dim-armor.csv \
CREATOR_BENCHMARK_OUT=/cursor/stores/bot/destiny-private/benchmark-out \
MANIFEST_SET_CACHE=/tmp/bungie-manifest/sets.json \
MANIFEST_ITEMS_CACHE=/tmp/bungie-manifest/items.json \
  dart run bin/creator_optimizer_benchmark.dart
```

Exotic / set matching uses Manifest **identity** (display name + class), not a
single item hash, so reissues/tiered copies count as owned. Set membership also
expands setItems hashes to same-name armor defs.

Privacy: the CSV, instance ids, and item names must not enter the public repo,
PR body, commits, or CI logs. Reports stay under the agent store / out path.
