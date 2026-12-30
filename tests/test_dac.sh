#!/usr/bin/env bash
# test_dac.sh - the DAC is off when nothing plays and on again for playback, awake while it is on
module_dir="$(cd "$(dirname "${BASH_SOURCE[0]}")/../module" && pwd)"
set -euo pipefail
PASS=0; FAIL=0
T=$(mktemp -d)
trap 'p=$(cat "$T/data/dac.pid" 2>/dev/null || true); [ -n "$p" ] && kill -TERM -"$p" 2>/dev/null; rm -rf "$T"' EXIT
pass() { PASS=$((PASS+1)); echo "PASS: $1"; }
fail() { FAIL=$((FAIL+1)); echo "FAIL: $1"; }
echo "=== dac.sh tests ==="
mkdir -p "$T/bin" "$T/snd/pcm0p/sub0" "$T/data"
printf '#!/bin/sh\necho 1\n' > "$T/bin/getprop"
# the fake pin driver: keeps the line format of the real file
printf '#!/bin/sh\necho " 13:001$1%s" > "%s/pin"\n' 0110 "$T" > "$T/bin/setpin"
chmod +x "$T/bin/getprop" "$T/bin/setpin"
export PATH="$T/bin:$PATH" M308_DATA="$T/data" M308_GPIO="$T/pin" M308_SND="$T/snd" M308_WL="$T" \
    M308_SET="$T/bin/setpin" M308_H2W="$T/h2w" M308_DELAY=0 M308_TICK=0.1 M308_HOLD=3
dac() { sh "$module_dir/dac.sh" "$@"; }
status_file="$T/snd/pcm0p/sub0/status"
level() { grep -o '13:....' "$T/pin" | cut -c7; }
await() { for _ in $(seq 1 60); do [ "$(level)" = "$1" ] && return 0; sleep 0.1; done; return 1; }
lock_is() { sleep 0.3; [ -f "$T/wake_$1" ]; }

echo " 13:00110110" > "$T/pin"; echo closed > "$status_file"; echo 1 > "$T/h2w"
dac start
await 0 && pass "idle: switched off" || fail "not switched off"
lock_is unlock && pass "lets the player sleep" || fail "wake lock kept"
rm -f "$T"/wake_*
echo "state: RUNNING" > "$status_file"
await 1 && pass "playback: on again" || fail "not switched on"
lock_is lock && [ ! -f "$T/wake_unlock" ] && pass "awake while on" || fail "no wake lock while playing"
sleep 0.6; [ "$(level)" = 1 ] && pass "stays on while playing" || fail "switched off while playing"
echo closed > "$status_file"
await 0 && pass "pause: switched off" || fail "pause"
[ "$(dac status)" = "1 0" ] && pass "status" || fail "status $(dac status)"
dac set 0 >/dev/null
[ "$(level)" = 1 ] && pass "fix off: stock state back" || fail "set 0"
sleep 0.6; [ "$(level)" = 1 ] && pass "watcher gone" || fail "still watching"
dac set 1 >/dev/null
await 0 && pass "fix on again: works at once" || fail "set 1"
# headphones pulled out: the firmware switched it off, turning the fix off must not power it
echo 0 > "$T/h2w"; dac set 0 >/dev/null
[ "$(level)" = 0 ] && pass "no headphones: left off" || fail "powered without headphones"

echo "=== dac.sh test results: $PASS passed, $FAIL failed ==="
[ "$FAIL" -eq 0 ]
