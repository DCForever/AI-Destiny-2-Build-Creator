# Creator-loadout optimizer benchmark (DBD-35)

## Snapshot (network, once)

```bash
# From monorepo root. Uses public Bungie Manifest JSON (no API key).
node scripts/benchmark/snapshot-creator-targets.mjs
```

Writes `flutter/packages/domain/test/fixtures/benchmark/creator_targets.json`.
Do **not** run from CI.

## Offline harness

```bash
cd flutter/packages/domain
dart test test/creator_benchmark_test.dart
CREATOR_BENCHMARK_OUT=build/benchmark dart run bin/creator_optimizer_benchmark.dart
```

CI uploads the `creator-optimizer-benchmark` artifact (Markdown + JSON).
