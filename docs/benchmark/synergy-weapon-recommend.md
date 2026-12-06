# Weapon recommend — partial-spec hold-out (top-3)

Synthetic aggregates (`test/fixtures/benchmark/weapon_peer_corpus.json` + owned Uses names as inventory).

| Metric | Off | On | Delta |
| --- | ---: | ---: | ---: |
| Top-3 hit rate (owned Uses names) | 29.17% | 62.50% | +33.33 pp |

- Scored builds: 8 / 8
- Oracle owned Uses names: 24
- Headline: hold-out peer Uses + keyword; self excluded from corpus.

## Real-inventory hold-out (DBD-45 / ~613 creator loadouts)

Aggregates only (private run under `/cursor/stores/bot/destiny-private/benchmark-out/`; never commit CSV / instance ids).

| Metric | Off | On | Delta |
| --- | ---: | ---: | ---: |
| Top-3 hit rate (owned Uses names) | 1.88% | 24.42% | +22.54 pp |

- Scored builds: 559 / 604 peer-corpus rows (613 total creators; enrichment lacked Uses names for the rest)
- Oracle owned Uses names: 859
