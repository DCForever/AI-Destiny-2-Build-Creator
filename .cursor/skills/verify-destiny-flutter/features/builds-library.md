# Builds library

## Sub-features

- Load builds from the configured Warlock matrix JSON (`warlock_matrix.json`) and render the builds list with live count (`builds_count`, e.g. `Showing 3 of 3 builds`).
- Filter builds interactively via the search field (`builds_search_field`) and clear/restore the full list.
- Open any build detail view (`builds_row_<id>` → `builds_detail_view`) and navigate back to the builds list (`builds_detail_back`).

## How to get to it (user POV)

1. Launch the app; the **Builds** tab is active by default and displays all builds from the Warlock matrix file (`Showing 3 of 3 builds`).
2. Click the search bar and type `Nezarec`.
3. Confirm the visible count narrows to `Showing 1 of 3 builds` and `Nezarec's Sin Void` (`matrix_1`) is listed.
4. Click the `Nezarec's Sin Void` row to open its detail screen.
5. Click **Back** (`builds_detail_back`) to return to the builds list.

## Driving it with Flutter Driver

Seed mode: `builds-library` (seeds `warlock_matrix.json` with 3 Warlock builds: `matrix_0` Starfire Protocol Solar, `matrix_1` Nezarec's Sin Void, `matrix_2` Getaway Artist Arc).

```bash
SKILL=".cursor/skills/verify-destiny-flutter"
STATE="/tmp/verify-state-library"
DATA="/tmp/verify-data-library"
EVIDENCE="/opt/cursor/artifacts/verify-builds-library"

"$SKILL/scripts/launch.sh" --state-dir "$STATE" --data-dir "$DATA" --evidence-dir "$EVIDENCE" --mode builds-library
"$SKILL/scripts/doctor.sh" --state-dir "$STATE"
"$SKILL/scripts/drive.sh" --state-dir "$STATE" --journey builds-library
"$SKILL/scripts/cleanup.sh" --state-dir "$STATE" --remove-data-dir
```

Real widget keys exercised (`flutter/apps/windows_host/lib/builds_mock/`):

- `builds_list_section` — builds list wrapper (`builds_mock_page.dart`).
- `builds_count` — filtered/total build count text (`Showing 3 of 3 builds` → `Showing 1 of 3 builds`).
- `builds_search_field` — search `TextField`.
- `builds_row_matrix_1` — matching build row after filtering for `Nezarec`.
- `builds_detail_view` — build detail container (`builds_mock_page_build_detail.dart`).
- `builds_detail_back` — back button returning to the builds list.

Evidence produced in `$EVIDENCE`:

- `01_library_all.png`, `02_library_filtered.png`, `03_library_detail.png`.
- `builds-library_report.json` — initial count, filtered count, `network_sent_count == 0`, `mutated_data_files == []`.

## Gotchas

- **Default Warlock matrix path:** The app reads `warlock_matrix_path` from `settings.json` (or falls back to a default path if unset). `seed-data.sh` writes `settings.json` pointing explicitly at `$DATA_DIR/seed_sources/warlock_matrix.json` so the library never touches a developer's real files.
- **`warlock_matrix.json` schema requirements:** The loader expects a top-level JSON object with a `"builds"` list (and subclass/exotic fields recognized by `WarlockMatrixLoader`). Row keys are assigned as `builds_row_matrix_<index>` when builds have no explicit `id`.
- **Read-only journey:** Browsing, searching, and opening/closing a build detail must leave `VERIFY_DATA_DIR` completely untouched (`mutated_data_files == []`) and produce zero Bungie writes.
