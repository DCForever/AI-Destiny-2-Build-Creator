# Static synergy coverage table

Daniel review surface (2026-12-04): every offline entity-store description scanned for curated synergy verbs, including rows with grade **none**.

**Not** optimizer wiring, **not** app UI, **not** a toggle. Read-only toward Bungie / entity stores.

| Artifact | Path |
| --- | --- |
| Table (CSV) | [`coverage-table.csv`](./coverage-table.csv) — full per-item rows |
| Summary (Markdown) | [`coverage-table.md`](./coverage-table.md) — counts only; points at CSV |
| Source snapshot (CI input) | [`source-snapshot.json.gz`](./source-snapshot.json.gz) — gzipped for CI diff size |
| Generator | `web/NextJS/scripts/synergy/generate-coverage-table.mts` |
| Match logic | `web/NextJS/src/lib/synergies/staticCoverageTable.ts` |

## Rules used (existing — not invented)

| Concern | Source | Behavior in this table |
| --- | --- | --- |
| Verb vocabulary | `web/NextJS/src/data/synergyVerbs.ts` (+ Dart `sandbox_data` port) | Curated keyword verbs only |
| Verb aliases / plurals / element-prefix | `resolveVerbSubType` | e.g. Suppress → Suppression; Stasis Shards → Stasis Shard |
| Description tagging | Spec 013 `deriveAbilityVerbs` word-boundary | `\bVerb\b` on description text; no loose substring |
| Element implication | **DBR-SYN-013** / `impliedElementForVerb` | Scorch → Solar, Bolt Charge → Arc, …; agnostic verbs stay element-null |

### Item-level grade (`strong` / `weak` / `none`)

Deterministic rule in `gradeSynergyStrength` (Daniel 2026-12-04):

1. **none** — no curated verb matched in the description.
2. **strong** — at least one matched verb appears with a *producer/apply* cue in a short window before it: create(s), grant(s), apply/applies, spawn(s), cause(s), spread(s), inflict(s), generate(s), gain(s), give(s), provide(s), add(s), build(s), trigger(s), become, makes you.
3. **weak** — curated verb(s) matched, but only *reactive/benefit* cues (while / when / after / against / bonus to|against|from / damage to …) or a bare mention without a producer cue.
4. If both strong and weak cues appear on the row, grade is **strong**.

Build evidence-link tiers (**DBR-GUID-001** `supported` / `weak` / `missing`) are not used here.

### Categories covered (entity stores)

armor-mod, artifact-perk, weapon-perk (includes barrels / magazines / sights), weapon-intrinsic, origin-trait, set-bonus, exotic-armor-perk, exotic-weapon-perk, exotic-weapon-catalyst, aspect, fragment, **ability** (grenade / melee / super / classAbility / movement from `entities/abilities`).

## Regenerate

From `web/NextJS` after a local entity-cache rebuild (`.cache/entities/<version>/`):

```bash
npx tsx scripts/synergy/generate-coverage-table.mts --from-entities
npx tsx scripts/synergy/generate-coverage-table.mts --check
```

CI regenerates from the committed `source-snapshot.json.gz` (no Bungie download) and fails if CSV/MD are stale, if any source row is missing, or if a matched verb fails glossary / element mapping. Snapshot is gzipped so `git diff` stays under Node’s default `execSync` maxBuffer used by CI gate scripts.

Spot-checks (equality): Rolling Storm `3218042543` → Bolt Charge → Arc; Incandescent `4293542123` → Scorch → Solar.

## Open questions for Daniel

4. **Artifact dedupe:** Rows are unique per `category + hash + name`. Shared perk hashes across historical artifact trees appear once. Prefer one row per artifact×perk even when hashes collide? *(default: keep unique-by-hash)*
5. **Agnostic verbs:** Armor Charge, Exhaust, Sliding match with empty `elements` (glossary `element: null`). Confirm that is correct for the “matched verb must map to an element” gate (implemented as: must resolve in glossary; null element allowed for agnostic entries). *(default: keep)*
6. **Novel / object-text keywords:** Gap-scan can propose Title-Case keywords not yet in `synergyVerbs.ts`. This table only marks **curated** verbs. Should novel hits be a second column later? *(default: curated-only for now)*
