# DIM CSV import

## Sub-features

- Navigate to **Settings** (`settings_page`) via the left navigation rail (`Settings` destination).
- View current import status for **DIM Armor CSV** (`dim_armor_csv_import_card`, `dim_armor_csv_import_status`) and **DIM Weapons CSV** (`dim_weapons_csv_import_card`, `dim_weapons_csv_import_status`), plus target private cache paths (`dim_armor_csv_import_cache_path`, `dim_weapons_csv_import_cache_path`).
- Select or enter a source `.csv` file path (`dim_armor_csv_import_source_field` / `dim_armor_csv_import_browse`, `dim_weapons_csv_import_source_field` / `dim_weapons_csv_import_browse`) and click **Import** (`dim_armor_csv_import_import`, `dim_weapons_csv_import_import`) to copy/parse the CSV read-only into `VERIFY_DATA_DIR/fill_in/dim_{armor,weapons}_inventory.csv`.

## How to get to it (user POV)

1. Open the app and click **Settings** in the left navigation rail.
2. Scroll down to the **Data migration** section containing **DIM Armor CSV** and **DIM Weapons CSV**.
3. Pick or enter the path to an exported DIM Armor CSV file and click **Import** (source file is read-only and never moved or deleted).
4. Confirm the card status updates from `not imported yet` to the imported row count and the cache file exists under `<dataDir>/fill_in/dim_armor_inventory.csv`.
5. Repeat for **DIM Weapons CSV**.

## Driving it with Flutter Driver

Seed mode: `dim-csv-import` (places source CSVs under `$DATA_DIR/seed_sources/dim_{armor,weapons}_inventory.csv` with an empty `$DATA_DIR/fill_in/` cache).

```bash
SKILL=".cursor/skills/verify-destiny-flutter"
STATE="/tmp/verify-state-dim-csv"
DATA="/tmp/verify-data-dim-csv"
EVIDENCE="/opt/cursor/artifacts/verify-dim-csv-import"

"$SKILL/scripts/launch.sh" --state-dir "$STATE" --data-dir "$DATA" --evidence-dir "$EVIDENCE" --mode dim-csv-import
"$SKILL/scripts/doctor.sh" --state-dir "$STATE"
"$SKILL/scripts/drive.sh" --state-dir "$STATE" --journey dim-csv-import
"$SKILL/scripts/cleanup.sh" --state-dir "$STATE" --remove-data-dir
```

Real widget keys (`flutter/apps/windows_host/lib/settings/settings_page.dart`, `dim_csv_import_card.dart`, `path_file_field.dart`):

- `host_nav_rail` + text `Settings` — navigates to `settings_page`.
- `settings_page` + descendant `ListView` — scrollable Settings body.
- `dim_armor_csv_import_card`, `dim_armor_csv_import_source_field`, `dim_armor_csv_import_browse`, `dim_armor_csv_import_import`, `dim_armor_csv_import_status`.
- `dim_weapons_csv_import_card`, `dim_weapons_csv_import_source_field`, `dim_weapons_csv_import_browse`, `dim_weapons_csv_import_import`, `dim_weapons_csv_import_status`.

Current status: **`drive.sh --journey dim-csv-import` fails fast at `tap(dim_armor_csv_import_source_field)`** because tapping the field opens the native OS file picker modal (see Gotchas). Per verification policy, the journey is **not** weakened or bypassed with internal setters.

## Gotchas

- **Native OS file picker blocks headless Flutter Driver on field tap:** `PathFileField` (`flutter/apps/windows_host/lib/settings/path_file_field.dart`) wires `onTap: widget.enabled ? _browse : null` directly onto the `TextField` (in addition to the adjacent Browse folder icon button). Calling `driver.tap(find.byValueKey('dim_armor_csv_import_source_field'))` immediately invokes `defaultOpenFilePathPicker` → `file_selector_linux` → modal `GtkFileChooserNative`, which blocks the Flutter Driver event loop until manually dismissed (`Timeout while executing tap`). `SettingsPage` does not expose `DimCsvImportCard.openFilePicker` to `Destiny2WindowsApp`, so headless end-to-end import cannot complete without either removing `onTap: _browse` from `TextField` (leaving the Browse button to open the picker) or injecting a test picker at the `FileSelectorPlatform` boundary.
- **Lazy `ListView` requires `scrollUntilVisible`, not `scrollIntoView`:** `SettingsPage` renders its cards inside a `ListView`. Cards below the fold (`dim_armor_csv_import_card`, `dim_weapons_csv_import_card`) are not built until scrolled into view, so calling `driver.scrollIntoView` directly hangs; always use `driver.scrollUntilVisible` against the `ListView` inside `settings_page`.
- **Known UI contrast bug visible in Settings (`01_dim_csv_before.png`):** When the entity cache is empty, `entity_cache_empty_warning` (`settings_page.dart`) sets `Card(color: Theme.of(context).colorScheme.tertiaryContainer)` (black in light theme) without setting the `Text` color to `onTertiaryContainer`, rendering dark text on a black card.
