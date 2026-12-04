# Static synergy coverage table

Read-only scan of offline entity-store descriptions against curated synergy verbs.
Matching rule: word-boundary curated verbs (`013 deriveAbilityVerbs`) + aliases; elements via `impliedElementForVerb` (DBR-SYN-013).
Grade: `strong` (produces/applies keyword) · `weak` (reacts to / benefits from) · `none` (no curated verb); strong wins if both.

- Manifest version: `245114.26.10.13.2000-1-bnet.66137`
- Total rows: **2581**
- Grade strong: **241**
- Grade weak: **147**
- Grade none: **2193**

## Counts by category

| Category | Count |
| --- | ---: |
| ability | 231 |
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

## Counts by grade

| Grade | Count |
| --- | ---: |
| strong | 241 |
| weak | 147 |
| none | 2193 |

## Counts by matched verb

| Verb | Rows |
| --- | ---: |
| Amplified | 34 |
| Armor Charge | 47 |
| Blind | 11 |
| Bolt Charge | 28 |
| Cure | 15 |
| Devour | 14 |
| Exhaust | 2 |
| Firesprite | 3 |
| Freeze | 19 |
| Frost Armor | 21 |
| Ignition | 5 |
| Invisibility | 7 |
| Ionic Trace | 3 |
| Jolt | 15 |
| Radiant | 24 |
| Restoration | 16 |
| Scorch | 31 |
| Sever | 4 |
| Shatter | 9 |
| Sliding | 12 |
| Slow | 15 |
| Stasis Crystal | 7 |
| Stasis Shard | 15 |
| Suspend | 9 |
| Tangle | 23 |
| Threadling | 11 |
| Transcendence | 7 |
| Unravel | 4 |
| Void Breach | 13 |
| Void Overshield | 16 |
| Volatile | 21 |
| Weaken | 15 |
| Woven Mail | 12 |

## Full rows

Per-item rows (description + matched verbs) live in [`coverage-table.csv`](./coverage-table.csv) so the Markdown stay reviewable and CI diffs stay under Node `execSync` default maxBuffer.
