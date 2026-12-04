# Fill In

## Sub-features

- Inspect a build with no persisted Fill In plan (`builds_fill_in_empty` / **Fill In** button enabled).
- Run **Fill In** (`builds_fill_in_button`) against cached DIM Armor and Weapons CSV exports (`fill_in/dim_armor_inventory.csv`, `fill_in/dim_weapons_inventory.csv`).
- Compute and persist `fill_in/missing_by_build.json` and `fill_in/optimize_by_build.json` under `VERIFY_DATA_DIR`, and show the result toast (`builds_optimize_toast` with Undo).
- Perform zero Bungie network calls during Fill In calculation.

## How to get to it (user POV)

1. Ensure DIM Armor CSV and DIM Weapons CSV are imported into the app cache (seeded in `fill-in` mode without pre-existing `missing_by_build.json`).
2. Open the **Builds** tab and click a build row (e.g. `Starfire Protocol Solar`, `matrix_0`).
3. Confirm the build detail shows the **Fill In** button (`builds_fill_in_button`) and no persisted plan yet.
4. Click **Fill In**.
5. Wait for the Fill In calculation to complete and observe the persisted plan summary and `builds_optimize_toast` SnackBar.

## Driving it with Flutter Driver

Seed mode: `fill-in` (copies `warlock_matrix.json`, `dim_armor_inventory.csv`, and `dim_weapons_inventory.csv` into `VERIFY_DATA_DIR`, intentionally omitting `missing_by_build.json` and `optimize_by_build.json`).

```bash
SKILL=".cursor/skills/verify-destiny-flutter"
STATE="/tmp/verify-state-fill-in"
DATA="/tmp/verify-data-fill-in"
EVIDENCE="/opt/cursor/artifacts/verify-fill-in"

"$SKILL/scripts/launch.sh" --state-dir "$STATE" --data-dir "$DATA" --evidence-dir "$EVIDENCE" --mode fill-in
"$SKILL/scripts/doctor.sh" --state-dir "$STATE"
"$SKILL/scripts/drive.sh" --state-dir "$STATE" --journey fill-in
"$SKILL/scripts/cleanup.sh" --state-dir "$STATE" --remove-data-dir
```

Real widget keys exercised (`flutter/apps/windows_host/lib/builds_mock/`):

- `builds_list_section` — builds list container.
- `builds_row_matrix_0` — build row for `matrix_0`.
- `builds_detail_view` — build detail pane.
- `builds_fill_in_button` — **Fill In** action button (`builds_mock_page_build_detail.dart`).
- `builds_optimize_toast` — SnackBar confirming optimization / Fill In result.

Evidence produced in `$EVIDENCE`:

- `01_fill_in_before.png`, `02_fill_in_after.png`.
- `fill-in_report.json` — before/after screenshots, `missing_by_build.json` creation and byte size, `mutated_data_files` (expected: `fill_in/missing_by_build.json` and `fill_in/optimize_by_build.json`), `bungie_write_count == 0`, `network_sent_count == 0`.
- `verify_audit.jsonl` — confirms no Bungie write calls occurred.

## Gotchas

- **Precondition: both DIM CSV caches must exist:** If `fill_in/dim_armor_inventory.csv` or `fill_in/dim_weapons_inventory.csv` is missing from `VERIFY_DATA_DIR`, Fill In cannot score owned rolls and reports missing cache state rather than writing a full plan. Use `--mode fill-in` with `seed-data.sh`.
- **Two files are written by design:** Fill In writes both `fill_in/missing_by_build.json` and `fill_in/optimize_by_build.json` in `VERIFY_DATA_DIR`. Treat those two paths as expected side effects; any other write or any Bungie network call is a failure.
- **Known UI contrast issue on `builds_optimize_toast`:** In light theme, the `Undo` action label inside the `builds_optimize_toast` SnackBar renders in low-contrast light text on a light-grey background (`builds_mock_page_build_detail.dart` / `flap_theme.dart`). The SnackBar widget is still present in the widget tree and readable via `getText` / `waitFor`.
- **Detail scrolling:** `builds_fill_in_button` can sit below the fold on smaller viewports; `drive_journey.dart` uses `scrollIntoView` before tapping.
