# Weapon recommend — partial-spec hold-out (top-3)

Synthetic aggregates (`test/fixtures/benchmark/weapon_peer_corpus.json` + owned Uses names as inventory).

| Metric | Off | On | Delta |
| --- | ---: | ---: | ---: |
| Top-3 hit rate (owned Uses names) | 29.17% | 62.50% | +33.33 pp |

- Scored builds: 8 / 8
- Oracle owned Uses names: 24
- Headline: hold-out peer Uses + keyword; self excluded from corpus.
- Real-inventory aggregates live under `/cursor/stores/bot/destiny-private/benchmark-out/` (never commit CSV / instance ids).

## Coverage note vs Part A set-derive (43.11%)

Part B already falls back from keyword-gated peers to exotic+subclass peers when the keyword pool is empty. On this fixture that raises peer-corpus coverage from 37.5% → 100%.

A cheap Part A broaden (exotic+subclass majority without keyword/reason), measured offline without changing PR 104: set-derive would rise from **43.11% → 95.25%** (+52.13 pp) on the 610 eligible creator targets.
