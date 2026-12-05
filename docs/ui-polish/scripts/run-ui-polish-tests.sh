#!/usr/bin/env bash
# Read-only UI polish widget/golden smoke. Fixtures only; no network writes.
set -euo pipefail
ROOT="$(cd "$(dirname "$0")/../../.." && pwd)"
OUT="${ROOT}/.ui-polish-out"
mkdir -p "$OUT"
HOST="${ROOT}/flutter/apps/windows_host"
cd "$HOST"
export UI_POLISH_SKIP_GOLDENS="${UI_POLISH_SKIP_GOLDENS:-1}"
flutter test \
  test/ui_polish_flow_test.dart \
  test/ui_polish_golden_baselines_test.dart \
  2>&1 | tee "${OUT}/ui-polish-tests.log"
echo "LOG=${OUT}/ui-polish-tests.log"
