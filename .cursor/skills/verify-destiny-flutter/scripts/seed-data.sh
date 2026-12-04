#!/usr/bin/env bash
set -euo pipefail

# Seeds an empty isolated data directory for verify-destiny-flutter journeys.
# Usage: seed-data.sh <data-dir> [apply-dry-run|fill-in|builds-library|dim-csv-import]

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
FIXTURES_DIR="$(cd "$SCRIPT_DIR/../fixtures" && pwd)"

DATA_DIR="${1:-}"
MODE="${2:-apply-dry-run}"

if [[ -z "$DATA_DIR" ]]; then
  echo "Usage: $0 <empty-data-dir> [apply-dry-run|fill-in|builds-library|dim-csv-import]" >&2
  exit 2
fi

if [[ -e "$DATA_DIR" ]] && [[ -n "$(ls -A "$DATA_DIR" 2>/dev/null)" ]]; then
  echo "ERROR: data dir is not empty: $DATA_DIR" >&2
  exit 2
fi

mkdir -p "$DATA_DIR/fill_in" "$DATA_DIR/settings" "$DATA_DIR/seed_sources"
cp "$FIXTURES_DIR/warlock_matrix.json" "$DATA_DIR/seed_sources/warlock_matrix.json"
cp "$FIXTURES_DIR/dim_armor_inventory.csv" "$DATA_DIR/seed_sources/dim_armor_inventory.csv"
cp "$FIXTURES_DIR/dim_weapons_inventory.csv" "$DATA_DIR/seed_sources/dim_weapons_inventory.csv"

case "$MODE" in
  apply-dry-run)
    cp "$FIXTURES_DIR/dim_armor_inventory.csv" "$DATA_DIR/fill_in/dim_armor_inventory.csv"
    cp "$FIXTURES_DIR/dim_weapons_inventory.csv" "$DATA_DIR/fill_in/dim_weapons_inventory.csv"
    cp "$FIXTURES_DIR/missing_by_build.json" "$DATA_DIR/fill_in/missing_by_build.json"
    ;;
  fill-in)
    cp "$FIXTURES_DIR/dim_armor_inventory.csv" "$DATA_DIR/fill_in/dim_armor_inventory.csv"
    cp "$FIXTURES_DIR/dim_weapons_inventory.csv" "$DATA_DIR/fill_in/dim_weapons_inventory.csv"
    ;;
  builds-library)
    cp "$FIXTURES_DIR/dim_armor_inventory.csv" "$DATA_DIR/fill_in/dim_armor_inventory.csv"
    cp "$FIXTURES_DIR/dim_weapons_inventory.csv" "$DATA_DIR/fill_in/dim_weapons_inventory.csv"
    ;;
  dim-csv-import)
    # Leave fill_in/ empty so DIM CSV import starts from "not imported yet".
    ;;
  *)
    echo "ERROR: unknown seed mode '$MODE' (expected: apply-dry-run|fill-in|builds-library|dim-csv-import)" >&2
    exit 2
    ;;
esac

echo "Seeded $DATA_DIR (mode=$MODE)"
