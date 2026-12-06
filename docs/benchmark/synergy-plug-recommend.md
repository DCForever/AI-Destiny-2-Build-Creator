# Plug recommend — partial-spec hold-out (aspects/fragments/mods)

Synthetic aggregates (`test/fixtures/benchmark/plug_peer_corpus.json`).

| Metric | Off | On | Delta |
| --- | ---: | ---: | ---: |
| Top-N hit rate (creator plug names) | 0.00% | 68.75% | +68.75 pp |

- Scored builds: 8 / 8
- Oracle plug names: 64
- Headline: hold-out peer aspects/fragments/mods + keyword; self excluded.

## Real-inventory hold-out (DBD-45 / ~613 creator loadouts)

Aggregates only (private run under `/cursor/stores/bot/destiny-private/benchmark-out/`; never commit CSV / instance ids).

| Metric | Off | On | Delta |
| --- | ---: | ---: | ---: |
| Top-N hit rate (creator plug names) | 0.26% | 20.84% | +20.58 pp |

- Scored builds: 610 / 610 peer-corpus rows (613 total creators; enrichment lacked plugs for 3)
- Oracle plug names: 14375
