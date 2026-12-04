#!/usr/bin/env bash
set -euo pipefail

# Runs a real user journey against the launched Flutter app via Flutter Driver.
# Usage: drive.sh --state-dir <dir> --journey apply-dry-run|fill-in|builds-library|dim-csv-import

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
STATE_DIR=""
JOURNEY="apply-dry-run"

while [[ $# -gt 0 ]]; do
  case "$1" in
    --state-dir) STATE_DIR="$2"; shift 2 ;;
    --journey) JOURNEY="$2"; shift 2 ;;
    *) echo "Unknown arg: $1" >&2; exit 2 ;;
  esac
done

if [[ -z "$STATE_DIR" || ! -f "$STATE_DIR/session.env" ]]; then
  echo "ERROR: missing $STATE_DIR/session.env (run launch.sh first)" >&2
  exit 2
fi

# shellcheck disable=SC1090
source "$STATE_DIR/session.env"

PACKAGE_CONFIG="$REPO_ROOT/flutter/.dart_tool/package_config.json"
cd "$HOST_DIR"
dart run --packages="$PACKAGE_CONFIG" "$SCRIPT_DIR/drive_journey.dart" \
  "$VM_URL" \
  "$JOURNEY" \
  "$DATA_DIR" \
  "$EVIDENCE_DIR" \
  "$AUDIT_LOG"
