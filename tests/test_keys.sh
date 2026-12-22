#!/usr/bin/env bash
# test_keys.sh - the Up and Down buttons are mapped in the system key layout
module_dir="$(cd "$(dirname "${BASH_SOURCE[0]}")/../module" && pwd)"

PASS=0
FAIL=0
T=$(mktemp -d)
trap 'rm -rf "$T"' EXIT
pass() { PASS=$((PASS+1)); echo "PASS: $1"; }
fail() { FAIL=$((FAIL+1)); echo "FAIL: $1"; }
check() { if [ "$2" = "$3" ]; then pass "$1"; else fail "$1 (got '$2', want '$3')"; fi; }

echo "=== keys.sh tests ==="
mkdir -p "$T/data" "$T/mod/system/usr/keylayout"
cp "$module_dir/keys.sh" "$T/mod/"
cp "$module_dir/system/usr/keylayout/mtk-kpd.kl" "$T/mod/system/usr/keylayout/"
KL="$T/mod/system/usr/keylayout/mtk-kpd.kl"
# on the device the layout in use is the module file itself (bind mount): same file here
export M308_DATA="$T/data" M308_KL_LIVE="$KL"
export M308_KPD="$T/kpd_call_state" M308_WAKE_DELAY=0
mkdir -p "$T/bin"
printf '#!/bin/sh\necho 1\n' > "$T/bin/getprop"
printf '#!/bin/sh\nexit 0\n' > "$T/bin/setsid"   # no background job in the test
chmod +x "$T/bin/getprop" "$T/bin/setsid"
export PATH="$T/bin:$PATH"
echo 1 > "$M308_KPD"
keys() { sh "$T/mod/keys.sh" "$@"; }

echo "--- shipped layout = defaults ---"
keys start
check "default status, no reboot needed" "$(keys status)" "108 100 0 0"
check "Down = play/pause in the shipped layout" "$(grep -c '^key 114 *MEDIA_PLAY_PAUSE' "$KL")" "1"
check "Up = next in the shipped layout" "$(grep -c '^key 115 *MEDIA_NEXT' "$KL")" "1"
cp "$KL" "$T/shipped.kl"
keys start
check "start leaves the shipped layout as it is" "$(cmp -s "$KL" "$T/shipped.kl" && echo same)" "same"

echo "--- change the actions ---"
check "set returns ok" "$(keys set 100 103)" "ok"
check "Up = play/pause" "$(grep -c '^key 115 *MEDIA_PLAY_PAUSE' "$KL")" "1"
check "Down = previous" "$(grep -c '^key 114 *MEDIA_PREVIOUS' "$KL")" "1"
check "status: reboot needed" "$(keys status)" "100 103 1 1"
keys start   # reboot
check "status after the reboot" "$(keys status)" "100 103 0 0"
keys set 100 100 >/dev/null
check "only the changed button is marked" "$(keys status)" "100 100 0 1"
keys start   # reboot

echo "--- Nothing -> button unmapped ---"
keys set 0 0 >/dev/null
check "key 115 unmapped" "$(grep -c '^#key 115 *VOLUME_UP' "$KL")" "1"
check "key 114 unmapped" "$(grep -c '^#key 114 *VOLUME_DOWN' "$KL")" "1"
check "other lines of the layout untouched" "$(grep -c '^key 108 *MEDIA_NEXT' "$KL")" "1"

echo "--- old five value config keeps its short actions ---"
echo "103 108 100 116 800" > "$T/data/keys.conf"
check "status from an old config" "$(keys status | cut -d' ' -f1-2)" "103 100"

echo "--- invalid values rejected ---"
check "bad set rejected" "$(keys set 1 2)" "bad"
check "old five value set rejected" "$(keys set 108 103 100 0 600)" "bad"

echo "--- buttons wake the player ---"
echo 1 > "$M308_KPD"
keys start
check "start lets the buttons wake the player" "$(cat "$M308_KPD")" "2"
echo 1 > "$M308_KPD"
keys wake
check "set again after the boot" "$(cat "$M308_KPD")" "2"
M308_KPD="$T/absent" sh "$T/mod/keys.sh" start
check "no driver file: nothing created" "$([ -e "$T/absent" ] && echo yes || echo no)" "no"

echo ""
echo "=== keys.sh test results: $PASS passed, $FAIL failed ==="
[ "$FAIL" -eq 0 ]
