#!/usr/bin/env bash
set -euo pipefail

# Read-only doctor check for a running verify-destiny-flutter session.
# Checks: (1) processes up, (2) right build/repo/entrypoint, (3) VM service port
# belongs to our process tree + Flutter Driver health OK, (4) zero external network.
#
# Usage: doctor.sh --state-dir <dir>

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
STATE_DIR=""

while [[ $# -gt 0 ]]; do
  case "$1" in
    --state-dir) STATE_DIR="$2"; shift 2 ;;
    *) echo "Unknown arg: $1" >&2; exit 2 ;;
  esac
done

if [[ -z "$STATE_DIR" || ! -f "$STATE_DIR/session.env" ]]; then
  echo "DOCTOR_FAIL: missing $STATE_DIR/session.env" >&2
  exit 1
fi

# shellcheck disable=SC1090
source "$STATE_DIR/session.env"

FAIL=0

check_pid() {
  local label="$1"
  local pid="$2"
  if [[ -z "$pid" ]] || ! kill -0 "$pid" 2>/dev/null; then
    echo "FAIL [process] $label pid=${pid:-missing} is not running"
    FAIL=1
  else
    echo "OK   [process] $label pid=$pid alive"
  fi
}

check_pid "xvfb" "${XVFB_PID:-}"
check_pid "flutter_wrapper" "${WRAPPER_PID:-}"
check_pid "app_binary" "${APP_PID:-}"

# Right build: verify binary path is inside this repo's windows_host build tree.
if [[ -n "${APP_PID:-}" && -r "/proc/$APP_PID/cmdline" ]]; then
  APP_CMD="$(tr '\0' ' ' < "/proc/$APP_PID/cmdline")"
  if [[ "$APP_CMD" == *"$HOST_DIR/build/linux/"*"destiny2_windows_host"* ]]; then
    echo "OK   [build]   binary matches repo build ($GIT_HEAD, $ENTRYPOINT)"
  else
    echo "FAIL [build]   unexpected binary cmdline: $APP_CMD"
    FAIL=1
  fi
else
  echo "FAIL [build]   cannot inspect /proc/${APP_PID:-?}/cmdline"
  FAIL=1
fi

# Port ownership: confirm VM_PORT is listening and owned by a PID in our tree.
collect_descendants() {
  local root="$1"
  echo "$root"
  local c
  for c in $(pgrep -P "$root" 2>/dev/null || true); do
    collect_descendants "$c"
  done
}

TREE_PIDS="$(collect_descendants "${WRAPPER_PID:-0}" | tr '\n' ' ')"
PORT_OWNER_PID=""
if command -v lsof >/dev/null 2>&1; then
  PORT_OWNER_PID="$(lsof -nP -iTCP:"$VM_PORT" -sTCP:LISTEN -t 2>/dev/null | head -n 1 || true)"
elif command -v ss >/dev/null 2>&1; then
  PORT_LINE="$(ss -ltnp "sport = :$VM_PORT" 2>/dev/null | grep -E ":$VM_PORT\\b" || true)"
  PORT_OWNER_PID="$(echo "$PORT_LINE" | sed -nE 's/.*pid=([0-9]+).*/\1/p' | head -n 1 || true)"
fi

PORT_OWNED=0
if [[ -n "$PORT_OWNER_PID" ]]; then
  for p in $TREE_PIDS; do
    if [[ "$p" == "$PORT_OWNER_PID" ]]; then
      PORT_OWNED=1
      break
    fi
  done
fi

if [[ "$PORT_OWNED" -eq 1 ]]; then
  echo "OK   [port]    127.0.0.1:$VM_PORT owned by our session tree (pid=$PORT_OWNER_PID)"
else
  echo "FAIL [port]    127.0.0.1:$VM_PORT owner pid=${PORT_OWNER_PID:-none} not in our session tree ($TREE_PIDS)"
  FAIL=1
fi

# Driver health + root widget check (read-only).
PACKAGE_CONFIG="$REPO_ROOT/flutter/.dart_tool/package_config.json"
if DRIVER_OUT="$(cd "$HOST_DIR" && dart run --packages="$PACKAGE_CONFIG" "$SCRIPT_DIR/check_driver_ready.dart" "$VM_URL" 15 2>&1)"; then
  echo "OK   [driver]  $DRIVER_OUT"
else
  echo "FAIL [driver]  $DRIVER_OUT"
  FAIL=1
fi

# Offline audit check (read-only).
if [[ -f "${AUDIT_LOG:-}" ]]; then
  SENT_COUNT="$(grep -c '"network_sent":true' "$AUDIT_LOG" || true)"
  BUNGIE_EXT_COUNT="$(grep '"blocked_external_http"' "$AUDIT_LOG" | grep -ci 'bungie' || true)"
  OTHER_EXT_COUNT="$(grep '"blocked_external_http"' "$AUDIT_LOG" | grep -civ 'bungie' || true)"
  if [[ "$SENT_COUNT" -eq 0 && "$BUNGIE_EXT_COUNT" -eq 0 ]]; then
    echo "OK   [offline] audit log clean (network_sent_true=0, blocked_bungie_http=0, blocked_other_http=$OTHER_EXT_COUNT)"
  else
    echo "FAIL [offline] unexpected Bungie/network activity (network_sent_true=$SENT_COUNT, blocked_bungie_http=$BUNGIE_EXT_COUNT)"
    FAIL=1
  fi
else
  echo "FAIL [offline] missing audit log: ${AUDIT_LOG:-unset}"
  FAIL=1
fi

if [[ "$FAIL" -ne 0 ]]; then
  echo "DOCTOR_FAIL" >&2
  exit 1
fi
echo "DOCTOR_OK"
