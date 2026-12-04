# Feature Map — Destiny 2 Flutter Host (`destiny2_windows_host`)

Index of user-facing journeys for `.cursor/skills/verify-destiny-flutter/`. Every feature file documents its sub-features, user path, Flutter Driver keys/recipe, and verified gotchas.

| Feature | File | Journey key (`drive.sh --journey`) | Seed mode (`seed-data.sh --mode`) | Status |
| --- | --- | --- | --- | --- |
| Apply (DRY-RUN) | [`apply-dry-run.md`](apply-dry-run.md) | `apply-dry-run` | `apply-dry-run` | Proven end-to-end |
| Fill In | [`fill-in.md`](fill-in.md) | `fill-in` | `fill-in` | Proven end-to-end |
| Builds library | [`builds-library.md`](builds-library.md) | `builds-library` | `builds-library` | Proven end-to-end |
| DIM CSV import | [`dim-csv-import.md`](dim-csv-import.md) | `dim-csv-import` | `dim-csv-import` | Types fixture paths into source fields; Browse opens OS picker (avoid under headless Driver) |

## Adding a new feature

1. Add a `<feature-slug>.md` file in this folder with the exact four H2 headings:
   - `## Sub-features`
   - `## How to get to it (user POV)`
   - `## Driving it with Flutter Driver`
   - `## Gotchas`
2. Use real widget `ValueKey`s from `flutter/apps/windows_host/lib/`. Never invent keys or weaken a failing journey.
3. If the feature ships behind an on/off toggle, include steps in `Driving it with Flutter Driver` for both toggle **off** and toggle **on**.
