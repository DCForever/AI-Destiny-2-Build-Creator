# Creator benchmark — partial-spec set match (hold-out)

Real inventory aggregates (private run; no instance ids). DBD-45 exotic+subclass majority enabled.

| Metric | Off | On | Delta |
| --- | ---: | ---: | ---: |
| Top-1 set-match rate | 1.15% | 14.75% | +13.61 pp |

- Scored builds: 610 / 613
- Derived a set target (rules 1–3): 95.25%
- Derived without exotic+subclass majority (rules 1+3 only): 43.11%
- Coverage lift from exotic+subclass majority: +52.13 pp
- Derive rule counts: creatorMajority 259, exoticSubclassMajority 322, none 29
- Headline: hold-out partial spec (exotic + subclass + keyword); self excluded from corpus.
