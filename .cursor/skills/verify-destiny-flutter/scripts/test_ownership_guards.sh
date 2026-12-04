#!/usr/bin/env bash
set -euo pipefail

# Self-test for verify-destiny-flutter data-dir ownership guards in launch.sh
# and cleanup.sh. Uses temp fixtures only and never deletes anything outside
# its own mktemp workspace.

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
REPO_ROOT="$(cd "$SCRIPT_DIR/../../../.." && pwd)"
CLEANUP="$SCRIPT_DIR/cleanup.sh"
LAUNCH="$SCRIPT_DIR/launch.sh"

REAL_BASE_TMP="$(realpath -e "${TMPDIR:-/tmp}")"
TEST_ROOT="$(mktemp -d "${REAL_BASE_TMP}/verify-guard-test.XXXXXX")"
trap '
  if [[ -n "${TEST_ROOT:-}" && -d "$TEST_ROOT" && ! -L "$TEST_ROOT" ]]; then
    case "$(realpath -e "$TEST_ROOT")" in
      "${REAL_BASE_TMP}/verify-guard-test."*) rm -rf -- "$TEST_ROOT" ;;
    esac
  fi
' EXIT

ISOLATED_TMP="$TEST_ROOT/tmp"
mkdir -p "$ISOLATED_TMP"

PASS=0
FAIL=0

pass() {
  PASS=$((PASS + 1))
  echo "PASS: $1"
}

fail() {
  FAIL=$((FAIL + 1))
  echo "FAIL: $1" >&2
}

write_state() {
  local state_dir="$1"
  local data_dir="$2"
  local session_id="$3"
  local evidence_dir="$4"
  mkdir -p "$state_dir"
  cat > "$state_dir/session.env" <<EOF
DATA_DIR=$data_dir
SESSION_ID=$session_id
EVIDENCE_DIR=$evidence_dir
EOF
}

expect_cleanup_refuses() {
  local name="$1"
  local state_dir="$2"
  local check_path="$3"
  local out rc
  set +e
  out="$(TMPDIR="$ISOLATED_TMP" "$CLEANUP" --state-dir "$state_dir" --remove-data-dir 2>&1)"
  rc=$?
  set -e
  if [[ "$rc" -eq 0 ]]; then
    fail "$name (cleanup exited 0 instead of refusing; out=$out)"
    return
  fi
  if [[ -n "$check_path" && ! -e "$check_path" && ! -L "$check_path" ]]; then
    fail "$name (path disappeared despite refusal: $check_path)"
    return
  fi
  pass "$name (rc=$rc)"
}

EVIDENCE_DIR="$TEST_ROOT/evidence"
mkdir -p "$EVIDENCE_DIR"
printf 'keep-me\n' > "$EVIDENCE_DIR/proof.txt"

# 1. cleanup refuses $HOME
STATE_HOME="$TEST_ROOT/state_home"
write_state "$STATE_HOME" "$HOME" "sess-home" "$EVIDENCE_DIR"
expect_cleanup_refuses "cleanup refuses \$HOME" "$STATE_HOME" "$HOME"

# 2. cleanup refuses /
STATE_ROOT="$TEST_ROOT/state_root"
write_state "$STATE_ROOT" "/" "sess-root" "$EVIDENCE_DIR"
expect_cleanup_refuses "cleanup refuses /" "$STATE_ROOT" "/"

# 3. cleanup refuses repo root
STATE_REPO="$TEST_ROOT/state_repo"
write_state "$STATE_REPO" "$REPO_ROOT" "sess-repo" "$EVIDENCE_DIR"
expect_cleanup_refuses "cleanup refuses repo root" "$STATE_REPO" "$REPO_ROOT"

# 4. cleanup refuses a dir under the prefix with no marker
DIR_NOMARKER="$ISOLATED_TMP/verify-destiny.nomarker"
mkdir -p "$DIR_NOMARKER"
printf 'keep\n' > "$DIR_NOMARKER/sentinel.txt"
STATE_NOMARKER="$TEST_ROOT/state_nomarker"
write_state "$STATE_NOMARKER" "$DIR_NOMARKER" "sess-nomarker" "$EVIDENCE_DIR"
expect_cleanup_refuses "cleanup refuses dir with no marker" "$STATE_NOMARKER" "$DIR_NOMARKER/sentinel.txt"

# 5. cleanup refuses a symlink to a marked dir
DIR_TARGET="$ISOLATED_TMP/verify-destiny.target"
mkdir -p "$DIR_TARGET"
printf 'sess-link\n' > "$DIR_TARGET/.verify-destiny-owned"
printf 'keep\n' > "$DIR_TARGET/sentinel.txt"
LINK_DATA="$ISOLATED_TMP/verify-destiny.symlink"
ln -s "$DIR_TARGET" "$LINK_DATA"
STATE_LINK="$TEST_ROOT/state_link"
write_state "$STATE_LINK" "$LINK_DATA" "sess-link" "$EVIDENCE_DIR"
expect_cleanup_refuses "cleanup refuses symlink to marked dir" "$STATE_LINK" "$DIR_TARGET/sentinel.txt"
if [[ ! -L "$LINK_DATA" ]]; then
  fail "symlink itself was removed despite refusal"
fi

# 6. cleanup refuses a marker with the wrong session id
DIR_WRONGID="$ISOLATED_TMP/verify-destiny.wrongid"
mkdir -p "$DIR_WRONGID"
printf 'other-session-id\n' > "$DIR_WRONGID/.verify-destiny-owned"
printf 'keep\n' > "$DIR_WRONGID/sentinel.txt"
STATE_WRONGID="$TEST_ROOT/state_wrongid"
write_state "$STATE_WRONGID" "$DIR_WRONGID" "expected-session-id" "$EVIDENCE_DIR"
expect_cleanup_refuses "cleanup refuses marker with wrong session id" "$STATE_WRONGID" "$DIR_WRONGID/sentinel.txt"

# 7. cleanup refuses a symlinked marker file
DIR_SYMMARKER="$ISOLATED_TMP/verify-destiny.symmarker"
mkdir -p "$DIR_SYMMARKER"
printf 'sess-symmarker\n' > "$TEST_ROOT/external_marker"
ln -s "$TEST_ROOT/external_marker" "$DIR_SYMMARKER/.verify-destiny-owned"
printf 'keep\n' > "$DIR_SYMMARKER/sentinel.txt"
STATE_SYMMARKER="$TEST_ROOT/state_symmarker"
write_state "$STATE_SYMMARKER" "$DIR_SYMMARKER" "sess-symmarker" "$EVIDENCE_DIR"
expect_cleanup_refuses "cleanup refuses symlinked ownership marker" "$STATE_SYMMARKER" "$DIR_SYMMARKER/sentinel.txt"

# 8. cleanup succeeds on a valid marked dir under the prefix and preserves evidence
DIR_VALID="$ISOLATED_TMP/verify-destiny.valid"
mkdir -p "$DIR_VALID"
printf 'sess-valid\n' > "$DIR_VALID/.verify-destiny-owned"
printf 'temp-data\n' > "$DIR_VALID/data.txt"
STATE_VALID="$TEST_ROOT/state_valid"
write_state "$STATE_VALID" "$DIR_VALID" "sess-valid" "$EVIDENCE_DIR"
set +e
valid_out="$(TMPDIR="$ISOLATED_TMP" "$CLEANUP" --state-dir "$STATE_VALID" --remove-data-dir 2>&1)"
valid_rc=$?
set -e
if [[ "$valid_rc" -ne 0 ]]; then
  fail "cleanup removes valid marked dir (rc=$valid_rc, out=$valid_out)"
elif [[ -e "$DIR_VALID" ]]; then
  fail "cleanup did not delete valid marked dir: $DIR_VALID"
elif [[ ! -f "$EVIDENCE_DIR/proof.txt" ]]; then
  fail "cleanup deleted evidence file"
else
  pass "cleanup removes valid marked dir and preserves evidence"
fi

# 9. launch refuses a non-empty dir it didn't create (even under the prefix)
DIR_EXISTING="$ISOLATED_TMP/verify-destiny.existing"
mkdir -p "$DIR_EXISTING"
printf 'user-file\n' > "$DIR_EXISTING/important.txt"
STATE_LAUNCH_1="$TEST_ROOT/state_launch_1"
set +e
l1_out="$(TMPDIR="$ISOLATED_TMP" "$LAUNCH" --state-dir "$STATE_LAUNCH_1" --data-dir "$DIR_EXISTING" --evidence-dir "$EVIDENCE_DIR" 2>&1)"
l1_rc=$?
set -e
if [[ "$l1_rc" -eq 0 ]]; then
  fail "launch refuses non-empty existing dir under prefix (exited 0; out=$l1_out)"
elif [[ ! -f "$DIR_EXISTING/important.txt" ]]; then
  fail "launch modified or deleted user file in existing dir"
else
  pass "launch refuses non-empty existing dir under prefix (rc=$l1_rc)"
fi

# 10. launch refuses a non-empty dir outside the prefix
DIR_OUTSIDE="$TEST_ROOT/outside_nonempty"
mkdir -p "$DIR_OUTSIDE"
printf 'user-file\n' > "$DIR_OUTSIDE/important.txt"
STATE_LAUNCH_2="$TEST_ROOT/state_launch_2"
set +e
l2_out="$(TMPDIR="$ISOLATED_TMP" "$LAUNCH" --state-dir "$STATE_LAUNCH_2" --data-dir "$DIR_OUTSIDE" --evidence-dir "$EVIDENCE_DIR" 2>&1)"
l2_rc=$?
set -e
if [[ "$l2_rc" -eq 0 ]]; then
  fail "launch refuses non-empty dir outside prefix (exited 0; out=$l2_out)"
elif [[ ! -f "$DIR_OUTSIDE/important.txt" ]]; then
  fail "launch touched file in dir outside prefix"
else
  pass "launch refuses non-empty dir outside prefix (rc=$l2_rc)"
fi

echo "Summary: passed=$PASS failed=$FAIL"
[[ "$FAIL" -eq 0 ]]
