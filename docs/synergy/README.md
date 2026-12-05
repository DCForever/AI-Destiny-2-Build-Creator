# Static synergy coverage table

Daniel review surface (updated 2026-12-05): every offline entity-store description scanned for **multi-column tags** (not verbs alone), including rows with grade **none**.

**Not** optimizer wiring, **not** app UI, **not** a toggle. Read-only toward Bungie / entity stores.

| Artifact | Path |
| --- | --- |
| Table (CSV, UTF-8 BOM) | [`coverage-table.csv`](./coverage-table.csv) — full per-item rows |
| Summary (Markdown, UTF-8) | [`coverage-table.md`](./coverage-table.md) — counts only |
| Source snapshot (CI input) | [`source-snapshot.json.gz`](./source-snapshot.json.gz) |
| Tag vocabulary | `web/NextJS/src/lib/synergies/staticCoverageTags.ts` |
| Generator | `web/NextJS/scripts/synergy/generate-coverage-table.mts` |

## Tag columns (deterministic, word-boundary, case-insensitive aliases)

| Column | What matches |
| --- | --- |
| `verbs` | Curated status verbs (`synergyVerbs.ts`) + aliases; **elemental debuff** expands to all debuff verbs |
| `elements` | Named elements (Arc/Solar/Void/…) + DBR-SYN-013 implied from verbs + `matching-element` ("same damage type" / "same element" / …); group expansions add element sets |
| `resources` | Orb of Power, Armor Charge, Primary/Special/Heavy ammo, ammo bricks/meter/generation, Heal/Restoration, elemental pickups; **Elemental pickup** expands to all pickups |
| `abilities` | grenade, melee, super, class ability |
| `weapons` | Heat / Primary·Special·Heavy ammo weapons, weapon types, weapon damage, reload/handling/range/flinch/stability/aim-assist, weapon final blows |
| `stats` | Health, Melee, Grenade, Super, Class, Weapons (incl. "+10 Super ▲", "weapon and grenade stats") |
| `origin_traits` | Named origin trait + `#hash` when description cites it (e.g. SUROS Synergy Origin Trait → `Suros Synergy#4008116374`) |

## Grade

1. **none** — no tag hits.
2. **strong** — any tag hit and a producer/apply cue (`create`, `grant`, `apply`/`applying`, `spawn`, `generate`, `give`, `provide`, `become`, `makes you`, `picking up`, …) **or** an investment-stat line (`+10 Super ▲`).
3. **weak** — tags present but only reactive/benefit cues (`while` / `when` / `against` / …) or bare mentions.
4. Strong wins when both cue classes appear.

## Exclusions (dropped, not graded)

- Descriptions containing **“has been deprecated and no longer functions”**.
- **Anti-Barrier / Overload / Unstoppable** \<weapon\> champion mods (artifact perk names).

Dropped counts are printed in the Markdown summary and generator output.

## Categories

armor-mod, artifact-perk, weapon-perk (includes barrels/mags/sights), weapon-intrinsic, origin-trait, set-bonus, exotic-armor-perk, exotic-weapon-perk, exotic-weapon-catalyst, aspect, fragment, ability.

## Regenerate

```bash
# cwd = web/NextJS, after entity cache exists
npx tsx scripts/synergy/generate-coverage-table.mts --from-entities
npx tsx scripts/synergy/generate-coverage-table.mts --check
```

## Open questions for Daniel

4. **Artifact dedupe:** unique per `category + hash + name` (default: keep).
5. **Agnostic verbs:** Armor Charge / Exhaust / Sliding may have empty `elements` (default: keep).
6. **Novel keywords:** only curated + explicit alias tables for now (default: curated-only).
