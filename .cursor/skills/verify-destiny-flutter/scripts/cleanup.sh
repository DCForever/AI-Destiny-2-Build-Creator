#!/usr/bin/env bash
set -euo pipefail

# Cleans up ONLY the exact PIDs launched by launch.sh (never kills by process name).
# Preserves evidence directory intact and confirms evidence survives cleanup.
# When --remove-data-dir is passed, deletes DATA_DIR ONLY if it is a real
# directory (not a symlink), resolves under ${TMPDIR:-/tmp}/verify-destiny.*,
# and holds a .verify-destiny-owned regular file matching SESSION_ID.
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

if [[ "$REMOVE_DATA_DIR" -eq 1 ]]; then
  if [[ -z "${DATA_DIR:-}" || -z "${SESSION_ID:-}" ]]; then
    echo "REFUSE: missing DATA_DIR or SESSION_ID in session.env; deleting nothing." >&2
    exit 1
  fi
  if [[ -L "$DATA_DIR" ]]; then
    echo "REFUSE: DATA_DIR is a symlink ($DATA_DIR); deleting nothing." >&2
    exit 1
  fi
  if [[ ! -d "$DATA_DIR" ]]; then
    echo "REFUSE: DATA_DIR is not an existing directory ($DATA_DIR); deleting nothing." >&2
    exit 1
  fi

  SAFE_TMP_ROOT="$(realpath -e "${TMPDIR:-/tmp}" 2>/dev/null || true)"
  if [[ -z "$SAFE_TMP_ROOT" || "$SAFE_TMP_ROOT" == "/" ]]; then
    echo "REFUSE: unsafe TMPDIR root '$SAFE_TMP_ROOT'; deleting nothing." >&2
    exit 1
  fi

  REAL_DATA_DIR="$(realpath -e "$DATA_DIR" 2>/dev/null || true)"
  if [[ -z "$REAL_DATA_DIR" || "$REAL_DATA_DIR" == "/" ]]; then
    echo "REFUSE: could not resolve DATA_DIR ($DATA_DIR); deleting nothing." >&2
    exit 1
  fi

  DATA_PARENT="$(dirname "$REAL_DATA_DIR")"
  DATA_BASE="$(basename "$REAL_DATA_DIR")"
  if [[ "$DATA_PARENT" != "$SAFE_TMP_ROOT" ]] || [[ ! "$DATA_BASE" =~ ^verify-destiny\.[A-Za-z0-9._-]+$ ]]; then
    echo "REFUSE: DATA_DIR ($REAL_DATA_DIR) is outside allowed prefix ${SAFE_TMP_ROOT}/verify-destiny.*; deleting nothing." >&2
    exit 1
  fi

  MARKER="$REAL_DATA_DIR/.verify-destiny-owned"
  if [[ -L "$MARKER" || ! -f "$MARKER" ]]; then
    echo "REFUSE: missing or non-regular ownership marker ($MARKER); deleting nothing." >&2
    exit 1
  fi

  MARKER_ID="$(tr -d '\r\n' < "$MARKER")"
  if [[ -z "$MARKER_ID" || "$MARKER_ID" != "$SESSION_ID" ]]; then
    echo "REFUSE: ownership marker session id mismatch for $REAL_DATA_DIR; deleting nothing." >&2
    exit 1
  fi

  rm -rf -- "$REAL_DATA_DIR"
fi

# Confirm evidence directory survives cleanup (when set).
if [[ -n "${EVIDENCE_DIR:-}" && -d "$EVIDENCE_DIR" ]]; then
  COUNT="$(find "$EVIDENCE_DIR" -maxdepth 2 -type f | wc -l | tr -d '[:space:]')"
  echo "CLEANUP_OK evidence_dir=$EVIDENCE_DIR surviving_files=$COUNT"
else
  echo "CLEANUP_OK"
fi
