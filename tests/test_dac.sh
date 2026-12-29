#!/usr/bin/env bash
# test_dac.sh - the DAC power pin is switched off after boot, but not while something plays
module_dir="$(cd "$(dirname "${BASH_SOURCE[0]}")/../module" && pwd)"
set -euo pipefail
PASS=0; FAIL=0
T=$(mktemp -d); trap 'rm -rf "$T"' EXIT
pass() { PASS=$((PASS+1)); echo "PASS: $1"; }
fail() { FAIL=$((FAIL+1)); echo "FAIL: $1"; }
echo "=== dac.sh tests ==="
mkdir -p "$T/bin" "$T/snd/pcm0p/sub0"
printf '#!/bin/sh\necho 1\n' > "$T/bin/getprop"; chmod +x "$T/bin/getprop"
run() { PATH="$T/bin:$PATH" M308_DATA="$T/data" M308_WL="$T" M308_GPIO="$T/pin" M308_SND="$T/snd" M308_DELAY=0 sh "$module_dir/dac.sh" boot; }
reset() { printf 'PIN: [MODE]\n 12:00110110\n 13:%s\n' "$1" > "$T/pin"; echo "$2" > "$T/snd/pcm0p/sub0/status"; }

reset 00110110 closed; run
[ "$(cat "$T/pin")" = "-wdout 13 0" ] && pass "pin on, silent: switched off" || fail "pin was not switched off"
reset 00000110 closed; run
grep -q '13:00000110' "$T/pin" && pass "pin already off: nothing written" || fail "wrote although off"
reset 00110110 "state: RUNNING"; run
grep -q '13:00110110' "$T/pin" && pass "playing: left alone" || fail "wrote while playing"

dac() { M308_DATA="$T/data" M308_GPIO="$T/pin" M308_SND="$T/snd" sh "$module_dir/dac.sh" "$@"; }
reset 00110110 closed
[ "$(dac status)" = "1 1" ] && pass "default: fix on, DAC powered" || fail "status: $(dac status)"
dac set 0 >/dev/null; grep -q '13:00110110' "$T/pin" && [ "$(dac status)" = "0 1" ] && pass "set 0 saves, pin untouched" || fail "set 0"
run; grep -q '13:00110110' "$T/pin" && pass "fix off: boot does nothing" || fail "boot ignored the switch"
dac set 1 >/dev/null; [ "$(cat "$T/pin")" = "-wdout 13 0" ] && pass "set 1 applies at once" || fail "set 1"
reset 00000110 closed; [ "$(dac status)" = "1 0" ] && pass "status: DAC off" || fail "status off"

reset 00110110 closed; rm -f "$T/wake_lock" "$T/wake_unlock"; run
[ "$(cat "$T/wake_lock")" = m308_dac ] && [ "$(cat "$T/wake_unlock")" = m308_dac ] && pass "stays awake for the delay, then lets go" || fail "wake lock"
grep -q 'after boot: fix=1' "$T/data/dac.log" && pass "writes when it ran" || fail "no log"

echo "=== dac.sh test results: $PASS passed, $FAIL failed ==="
[ "$FAIL" -eq 0 ]
