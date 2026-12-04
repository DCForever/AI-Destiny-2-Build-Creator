#!/usr/bin/env bash
set -euo pipefail

# Cleans up ONLY the exact PIDs launched by launch.sh (never kills by process name).
# Preserves evidence directory intact and confirms evidence survives cleanup.
#
# Usage: cleanup.sh --state-dir <dir> [--remove-data-dir]

STATE_DIR=""
REMOVE_DATA_DIR=0

while [[ $# -gt 0 ]]; do
  case "$1" in
    --state-dir) STATE_DIR="$2"; shift 2 ;;
    --remove-data-dir) REMOVE_DATA_DIR=1; shift ;;
    *) echo "Unknown arg: $1" >&2; exit 2 ;;
  esac
done

if [[ -z "$STATE_DIR" ]]; then
  echo "Usage: $0 --state-dir <dir> [--remove-data-dir]" >&2
  exit 2
fi

if [[ -f "$STATE_DIR/session.env" ]]; then
  # shellcheck disable=SC1090
  source "$STATE_DIR/session.env"
fi

# Try graceful flutter quit via FIFO first.
if [[ -p "$STATE_DIR/flutter.stdin" ]]; then
  printf 'q\n' > "$STATE_DIR/flutter.stdin" 2>/dev/null &
  sleep 1
fi

collect_descendants_bottom_up() {
  local root="$1"
  local c
  for c in $(pgrep -P "$root" 2>/dev/null || true); do
    collect_descendants_bottom_up "$c"
  done
  echo "$root"
}

kill_exact_pid() {
  local pid="$1"
  [[ -n "$pid" && "$pid" =~ ^[0-9]+$ ]] || return 0
  if ! kill -0 "$pid" 2>/dev/null; then
    return 0
  fi
  kill -TERM "$pid" 2>/dev/null || true
  for _ in $(seq 1 20); do
    if ! kill -0 "$pid" 2>/dev/null; then
      return 0
    fi
    sleep 0.1
  done
  kill -KILL "$pid" 2>/dev/null || true
}

# Kill recorded PIDs (and exact descendants of our recorded wrapper PID only).
if [[ -f "$STATE_DIR/flutter_wrapper.pid" ]]; then
  WPID="$(tr -d '[:space:]' < "$STATE_DIR/flutter_wrapper.pid")"
  if [[ -n "$WPID" ]] && kill -0 "$WPID" 2>/dev/null; then
    for dpid in $(collect_descendants_bottom_up "$WPID"); do
      kill_exact_pid "$dpid"
    done
  fi
fi

for pidfile in "$STATE_DIR/app.pid" "$STATE_DIR/flutter.pid" "$STATE_DIR/stdin_keeper.pid" "$STATE_DIR/xvfb.pid"; do
  if [[ -f "$pidfile" ]]; then
    PID="$(tr -d '[:space:]' < "$pidfile")"
    kill_exact_pid "$PID"
  fi
done

if [[ "$REMOVE_DATA_DIR" -eq 1 && -n "${DATA_DIR:-}" && -d "$DATA_DIR" ]]; then
  rm -rf "$DATA_DIR"
fi

# Confirm evidence directory survives cleanup (when set).
if [[ -n "${EVIDENCE_DIR:-}" && -d "$EVIDENCE_DIR" ]]; then
  COUNT="$(find "$EVIDENCE_DIR" -maxdepth 2 -type f | wc -l | tr -d '[:space:]')"
  echo "CLEANUP_OK evidence_dir=$EVIDENCE_DIR surviving_files=$COUNT"
else
  echo "CLEANUP_OK"
fi
