#!/usr/bin/env bash
# test_uninstall.sh - uninstall.sh must put the modem switch back and remove the data directory
module_dir="$(cd "$(dirname "${BASH_SOURCE[0]}")/../module" && pwd)"

set -euo pipefail

PASS=0
FAIL=0
TEST_DIR=$(mktemp -d)
cleanup() { rm -rf "$TEST_DIR" 2>/dev/null || true; }
trap cleanup EXIT

pass() { PASS=$((PASS+1)); echo "PASS: $1"; }
fail() { FAIL=$((FAIL+1)); echo "FAIL: $1"; }

echo "=== uninstall.sh tests ==="

# stubs for the Android commands that the generated script calls
BIN=$TEST_DIR/bin
mkdir -p "$BIN"
for c in settings am; do
    printf '#!/bin/sh\necho "%s $*" >> "%s/calls.txt"\n' "$c" "$TEST_DIR" > "$BIN/$c"
done
printf '#!/bin/sh\necho 1\n' > "$BIN/getprop"
printf '#!/bin/sh\n/bin/sleep 0\n' > "$BIN/sleep"
chmod +x "$BIN"/*

run_uninstall() { M308_DATA="$1" M308_SVCD="$2" sh "$module_dir/uninstall.sh"; }

echo "--- Test: modem switch off -> cleanup script, data removed ---"
D=$TEST_DIR/d1; S=$TEST_DIR/s1
mkdir -p "$D"; echo off > "$D/modem.conf"; echo "cell,bluetooth,wifi,nfc,wimax" > "$D/orig_radios"; echo 90 > "$D/charge.conf"
run_uninstall "$D" "$S"
[ ! -e "$D" ] && pass "data directory removed" || fail "data directory still there"
[ -x "$S/m308_cleanup.sh" ] && pass "cleanup script created and executable" || fail "cleanup script missing or not executable"
PATH="$BIN:$PATH" sh "$S/m308_cleanup.sh"
grep -q "settings put global airplane_mode_on 0" "$TEST_DIR/calls.txt" && pass "airplane mode switched off" || fail "airplane mode not switched off"
grep -q 'settings put global airplane_mode_radios cell,bluetooth,wifi,nfc,wimax' "$TEST_DIR/calls.txt" && pass "original radio list restored" || fail "radio list not restored"
grep -q "am broadcast -a android.intent.action.AIRPLANE_MODE --ez state false" "$TEST_DIR/calls.txt" && pass "airplane broadcast sent" || fail "no airplane broadcast"
[ ! -e "$S/m308_cleanup.sh" ] && pass "cleanup script deleted itself" || fail "cleanup script did not delete itself"

echo "--- Test: modem switch on -> nothing left behind ---"
D=$TEST_DIR/d2; S=$TEST_DIR/s2
mkdir -p "$D"; echo on > "$D/modem.conf"
run_uninstall "$D" "$S"
[ ! -e "$D" ] && [ ! -e "$S/m308_cleanup.sh" ] && pass "no cleanup script, data removed" || fail "unexpected leftovers"

echo "--- Test: damaged orig_radios -> default list, no command injection ---"
D=$TEST_DIR/d3; S=$TEST_DIR/s3
mkdir -p "$D"; echo off > "$D/modem.conf"; echo 'x"; touch /tmp/m308_injected; "' > "$D/orig_radios"
run_uninstall "$D" "$S"
if grep -q 'airplane_mode_radios "cell,bluetooth,wifi,nfc,wimax"' "$S/m308_cleanup.sh" && ! grep -q injected "$S/m308_cleanup.sh"; then
    pass "unsafe radio list replaced by the default"
else
    fail "unsafe radio list was written into the script"
fi

echo ""
echo "=== uninstall.sh test results: $PASS passed, $FAIL failed ==="
[ "$FAIL" -eq 0 ]
