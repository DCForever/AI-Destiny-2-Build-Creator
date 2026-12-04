# Static synergy coverage table

Read-only scan of offline entity-store descriptions against curated synergy verbs.
Matching rule: word-boundary curated verbs (`013 deriveAbilityVerbs`) + aliases; elements via `impliedElementForVerb` (DBR-SYN-013).

- Manifest version: `245114.26.10.13.2000-1-bnet.66137`
- Total rows: **2350**
- Has synergy: **336**
- No synergy: **2014**

## Counts by category

| Category | Count |
| --- | ---: |
| armor-mod | 190 |
| artifact-perk | 152 |
| aspect | 72 |
| exotic-armor-perk | 345 |
| exotic-weapon-catalyst | 30 |
| exotic-weapon-perk | 146 |
| fragment | 111 |
| origin-trait | 70 |
| set-bonus | 112 |
| weapon-intrinsic | 131 |
| weapon-perk | 991 |

## Counts by matched verb

| Verb | Rows |
| --- | ---: |
| Amplified | 30 |
| Armor Charge | 47 |
| Blind | 9 |
| Bolt Charge | 25 |
| Cure | 14 |
| Devour | 14 |
| Exhaust | 2 |
| Firesprite | 3 |
| Freeze | 7 |
| Frost Armor | 21 |
| Ignition | 5 |
| Invisibility | 7 |
| Ionic Trace | 3 |
| Jolt | 15 |
| Radiant | 15 |
| Restoration | 12 |
| Scorch | 22 |
| Sever | 4 |
| Shatter | 3 |
| Sliding | 12 |
| Slow | 13 |
| Stasis Crystal | 7 |
| Stasis Shard | 13 |
| Suspend | 9 |
| Tangle | 21 |
| Threadling | 11 |
| Transcendence | 7 |
| Unravel | 4 |
| Void Breach | 13 |
| Void Overshield | 14 |
| Volatile | 17 |
| Weaken | 15 |
| Woven Mail | 12 |

## Full rows

Per-item rows (description + matched verbs) live in [`coverage-table.csv`](./coverage-table.csv) so the Markdown stay reviewable and CI diffs stay under Node `execSync` default maxBuffer.
