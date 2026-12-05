#!/usr/bin/env bash
# Update UI polish golden PNGs locally. Fixtures only; never loosens tolerance.
set -euo pipefail
ROOT="$(cd "$(dirname "$0")/../../.." && pwd)"
OUT="${ROOT}/.ui-polish-out"
mkdir -p "$OUT"
HOST="${ROOT}/flutter/apps/windows_host"
cd "$HOST"
unset UI_POLISH_OMIT_GOLDENS || true
flutter test test/ui_polish_golden_baselines_test.dart --update-goldens \
  2>&1 | tee "${OUT}/update-goldens.log"
flutter test test/ui_polish_golden_baselines_test.dart \
  2>&1 | tee "${OUT}/compare-goldens.log"
echo "LOGS=${OUT}/update-goldens.log ${OUT}/compare-goldens.log"
