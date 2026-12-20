#!/usr/bin/env bash
# test_keys.sh - buttons without a long action are mapped in the key layout; the others go to m308keys
module_dir="$(cd "$(dirname "${BASH_SOURCE[0]}")/../module" && pwd)"

PASS=0
FAIL=0
T=$(mktemp -d)
trap 'rm -rf "$T"' EXIT
pass() { PASS=$((PASS+1)); echo "PASS: $1"; }
fail() { FAIL=$((FAIL+1)); echo "FAIL: $1"; }
check() { if [ "$2" = "$3" ]; then pass "$1"; else fail "$1 (got '$2', want '$3')"; fi; }

echo "=== keys.sh tests ==="
mkdir -p "$T/data" "$T/mod"
cp "$module_dir/keys.sh" "$T/mod/"
mkdir -p "$T/mod/system/usr/keylayout"
cp "$module_dir/system/usr/keylayout/mtk-kpd.kl" "$T/mod/system/usr/keylayout/"
# stand-in for m308keys: records its arguments
printf '#!/bin/sh\necho "$*" > "%s/args.txt"\n' "$T" > "$T/fake"
chmod +x "$T/fake"
KL="$T/mod/system/usr/keylayout/mtk-kpd.kl"
cp "$KL" "$T/live.kl"   # layout in use = the shipped one
export M308_DATA="$T/data" M308_KEYS="$T/fake" M308_KL_LIVE="$T/live.kl"
keys() { sh "$T/mod/keys.sh" "$@"; }
args() { sleep 0.3; cat "$T/args.txt" 2>/dev/null; rm -f "$T/args.txt"; }

echo "--- default: Down = native pause, Up goes to m308keys ---"
keys start; check "Up handled by m308keys, Down not" "$(args)" "108 103 0 0 600"
check "status: no reboot needed" "$(keys status | awk '{print $7}')" "0"

echo "--- Up without long action -> mapped in the layout, reboot needed ---"
keys set 108 0 100 0 600 >/dev/null
check "key 115 mapped to MEDIA_NEXT for next boot" "$(grep -c '^key 115 *MEDIA_NEXT' "$KL")" "1"
check "layout in use unchanged: m308keys still gets the Up button" "$(args)" "108 0 0 0 600"
check "status: reboot needed" "$(keys status | awk '{print $7}')" "1"

echo "--- after the reboot (layout in use updated) ---"
cp "$KL" "$T/live.kl"
keys start; check "m308keys gets nothing for both buttons" "$(args)" "0 0 0 0 600"
check "status: no reboot needed" "$(keys status | awk '{print $7}')" "0"

echo "--- long action on Down -> back to m308keys ---"
keys set 108 103 100 116 600 >/dev/null
check "key 114 unmapped for next boot" "$(grep -c '^#key 114 *VOLUME_DOWN' "$KL")" "1"
check "key 115 unmapped for next boot" "$(grep -c '^#key 115 *VOLUME_UP' "$KL")" "1"
check "status: reboot needed" "$(keys status | awk '{print $7}')" "1"
check "other lines of the layout untouched" "$(grep -c '^key 108 *MEDIA_NEXT' "$KL")" "1"

echo "--- invalid values rejected ---"
check "bad set rejected" "$(keys set 1 2 3 4 5)" "bad"

echo ""
echo "=== keys.sh test results: $PASS passed, $FAIL failed ==="
[ "$FAIL" -eq 0 ]
