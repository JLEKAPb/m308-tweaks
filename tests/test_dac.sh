#!/usr/bin/env bash
# test_dac.sh - the DAC is off when idle with the screen off, on at a key or screen on, never on over a stream
module_dir="$(cd "$(dirname "${BASH_SOURCE[0]}")/../module" && pwd)"
set -euo pipefail
PASS=0; FAIL=0
T=$(mktemp -d)
trap 'p=$(cat "$T/data/dac.pid" 2>/dev/null || true); [ -n "$p" ] && kill -TERM -"$p" 2>/dev/null; rm -rf "$T"' EXIT
pass() { PASS=$((PASS+1)); echo "PASS: $1"; }
fail() { FAIL=$((FAIL+1)); echo "FAIL: $1"; }
echo "=== dac.sh tests ==="
mkdir -p "$T/bin" "$T/snd/pcm0p/sub0" "$T/data"
# the player runs the script with mksh
if command -v mksh >/dev/null; then ln -s "$(command -v mksh)" "$T/bin/sh"; fi
printf '#!/bin/sh\necho 1\n' > "$T/bin/getprop"
# the fake pin driver keeps the line format of the real file and notes a switch on over an open stream
cat > "$T/bin/setpin" <<X
#!/bin/sh
echo " 13:001\${1}0110" > "$T/pin"
if [ "\$1" = 1 ] && ! grep -q closed "$T/snd/pcm0p/sub0/status"; then echo loud >> "$T/loud"; fi
X
# a key press: getevent returns when the file "key" appears
cat > "$T/bin/getevent" <<X
#!/bin/sh
while [ ! -f "$T/key" ]; do sleep 0.05; done
rm -f "$T/key"
X
chmod +x "$T/bin/getprop" "$T/bin/setpin" "$T/bin/getevent"
export PATH="$T/bin:$PATH" M308_DATA="$T/data" M308_GPIO="$T/pin" M308_SND="$T/snd" M308_WL="$T" \
    M308_BL="$T/bl" M308_SET="$T/bin/setpin" M308_DELAY=0 M308_TICK=0.1 M308_HOLD=5
dac() { sh "$module_dir/dac.sh" "$@"; }
st="$T/snd/pcm0p/sub0/status"
play() { echo "state: RUNNING" > "$st"; }
stop_sound() { echo closed > "$st"; }
level() { grep -o '13:....' "$T/pin" | cut -c7; }
await() { for _ in $(seq 1 60); do [ "$(level)" = "$1" ] && return 0; sleep 0.1; done; return 1; }
stays() { sleep 1.2; [ "$(level)" = "$1" ]; }
locked() { sleep 0.4; rm -f "$T/wake_lock" "$T/wake_unlock"; sleep 0.4; [ -f "$T/wake_lock" ]; }

echo " 13:00110110" > "$T/pin"; stop_sound; echo 120 > "$T/bl"
dac start
stays 1 && pass "screen on: stays on" || fail "off with the screen on"
echo 0 > "$T/bl"
await 0 && pass "screen off, idle: switched off" || fail "not switched off"
! locked && pass "lets the player sleep" || fail "wake lock kept"
touch "$T/key"
await 1 && pass "key press: on before the sound" || fail "key"
play
stays 1 && locked && pass "stays on and awake while playing" || fail "playing"
stop_sound
await 0 && pass "pause: switched off" || fail "pause"
play
stays 0 && pass "a stream that came first: not switched on" || fail "switched on over a stream"
touch "$T/key"
stays 0 && pass "a key during a stream: not switched on" || fail "key over stream"
echo 120 > "$T/bl"
stays 0 && pass "screen on during a stream: not switched on" || fail "screen over stream"
echo 0 > "$T/bl"; stop_sound; echo 120 > "$T/bl"
await 1 && pass "on once the stream is closed" || fail "recovery"
echo 0 > "$T/bl"; await 0 || true
[ "$(dac status)" = "1 0" ] && pass "status" || fail "status $(dac status)"
play; dac set 0 >/dev/null
[ "$(level)" = 0 ] && pass "fix off during a stream: not switched on" || fail "set 0 over stream"
stop_sound; dac set 1 >/dev/null; await 0 || true; echo 120 > "$T/bl"; await 1 || true; echo 0 > "$T/bl"; await 0 || true
dac set 0 >/dev/null
[ "$(level)" = 1 ] && pass "fix off, silent: stock state back" || fail "set 0"
[ "$(cat "$T/data/modem.conf")" = on ] && pass "fix off: modem back on" || fail "modem with set 0"
dac set 1 >/dev/null; [ "$(cat "$T/data/modem.conf")" = off ] && pass "fix on: modem off" || fail "modem with set 1"
dac set 0 >/dev/null
echo 0 > "$T/bl"; stays 1 && pass "watcher gone" || fail "still watching"
[ ! -f "$T/loud" ] && pass "never switched on over an open stream" || fail "switched on over a stream"

echo "=== dac.sh test results: $PASS passed, $FAIL failed ==="
[ "$FAIL" -eq 0 ]
