# Static synergy coverage table

Daniel review surface (updated 2026-12-05 round 3): every offline entity-store description scanned for **multi-column tags** (not verbs alone), including rows with grade **none**.

**Not** optimizer wiring, **not** app UI, **not** a toggle. Read-only toward Bungie / entity stores.

| Artifact | Path |
| --- | --- |
| Table (CSV, UTF-8 BOM at byte 0) | [`coverage-table.csv`](./coverage-table.csv) — full per-item rows |
| Summary (Markdown, UTF-8) | [`coverage-table.md`](./coverage-table.md) — counts only |
| Source snapshot (CI input) | [`source-snapshot.json.gz`](./source-snapshot.json.gz) |
| Tag vocabulary | `web/NextJS/src/lib/synergies/staticCoverageTags.ts` |
| Generator | `web/NextJS/scripts/synergy/generate-coverage-table.mts` |

## Tag columns (deterministic, word-boundary, case-insensitive aliases)

| Column | What matches |
| --- | --- |
| `verbs` | Curated status verbs + aliases + **inflections** (suppresses→Suppression, slide→Sliding, invisible→Invisibility, …) + plurals (Stasis crystals, Threadlings) + bare overshield→Void Overshield + **Damage Resistance** (damage resistance/reduction); **elemental debuff** expands |
| `elements` | Named elements + DBR-SYN-013 implied + `matching-element` |
| `resources` | Orb of Power, Armor Charge, ammo, Heal/Restoration, elemental pickups, **Ability / Grenade / Melee / Class ability energy** |
| `abilities` | grenade, melee, super, class ability (**Rift / Dodge / air dodge / Barricade**), finisher |
| `weapons` | Heat (incl. overheat / vent speed / heatsink — not bare vent), ammo-class weapons, weapon damage, reload/handling (**aim down sights**), flinch/range/…, weapon final blow(s) |
| `weapon_types` | Archetypes (Auto Rifle … Trace Rifle), longest-first |
| `stats` | Health, Melee, Grenade, Super, Class, Weapons |
| `origin_traits` | Named origin trait + `#hash` |
| `champions` | Barrier, Overload, Unstoppable, stun, anti-champion, champions |
| `conditions` | Final blow, Precision, Rapid final blows, Sustained damage, Airborne (not airborne effectiveness), Sprinting, Critically wounded, Surrounded, Powerful combatants, Combatant shields, Hip-fire, Stowed, Heavy/Light attack, Charged melee |

## Grade

1. **none** — no tag hits.
2. **strong** — any tag hit (incl. conditions) and a producer/apply cue **or** investment-stat line.
3. **weak** — tags present but only reactive/benefit cues or bare mentions.
4. Strong wins when both cue classes appear.

## Exclusions / false friends

Dropped rows: deprecated mods; Anti-Barrier/Overload/Unstoppable \<weapon\> champion mods.

Masked / excluded from tagging: construct-list mentions (`Constructs include …`), `scorched earth`, `woven needles`/`woven blades`, `slide distance`, `airborne effectiveness`, `lightly vented` / `vented barrel`. Restore/restoring ≠ Restoration; Radiance ≠ Radiant; Transcendent ≠ Transcendence.

## Encoding

- CSV: UTF-8 **with BOM** (`EF BB BF` at byte 0).
- Item names: em/en-dash → ASCII ` - `.
- Markdown: UTF-8 without BOM.

## Categories

armor-mod, artifact-perk, weapon-perk (includes barrels/mags/sights), weapon-intrinsic, origin-trait, set-bonus, exotic-armor-perk, exotic-weapon-perk, exotic-weapon-catalyst, aspect, fragment, ability.

## Regenerate

```bash
# cwd = web/NextJS, after entity cache exists
npx tsx scripts/synergy/generate-coverage-table.mts --from-entities
npx tsx scripts/synergy/generate-coverage-table.mts --check
```
