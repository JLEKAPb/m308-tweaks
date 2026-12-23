#!/usr/bin/env bash
# test_volume.sh - size of a volume wheel click = number of media volume steps
module_dir="$(cd "$(dirname "${BASH_SOURCE[0]}")/../module" && pwd)"

PASS=0
FAIL=0
T=$(mktemp -d)
trap 'rm -rf "$T"' EXIT
pass() { PASS=$((PASS+1)); echo "PASS: $1"; }
fail() { FAIL=$((FAIL+1)); echo "FAIL: $1"; }
check() { if [ "$2" = "$3" ]; then pass "$1"; else fail "$1 (got '$2', want '$3')"; fi; }

echo "=== volume.sh tests ==="
mkdir -p "$T/bin" "$T/data"
printf '#!/bin/sh\ncat "%s/stock" 2>/dev/null\n' "$T" > "$T/bin/getprop"
printf '#!/bin/sh\necho "$*" > "%s/prop"\n' "$T" > "$T/bin/resetprop"
chmod +x "$T/bin"/*
export PATH="$T/bin:$PATH" M308_DATA="$T/data" M308_SETTINGS="$T/settings.xml"
vol() { sh "$module_dir/volume.sh" "$@"; }
reboot() { rm -f "$T/prop"; vol boot; }
prop() { cat "$T/prop" 2>/dev/null; }
saved() { sed -n "s/.*name=\"$1\" value=\"\([0-9]*\)\".*/\1/p" "$M308_SETTINGS"; }
cat > "$M308_SETTINGS" <<'X'
<settings version="169">
  <setting id="1" name="volume_music_headset" value="10" package="android" />
  <setting id="2" name="volume_music_speaker" value="15" package="android" />
  <setting id="3" name="volume_ring" value="7" package="android" />
  <setting id="4" name="volume_music" value="1" package="android" />
</settings>
X
cp "$M308_SETTINGS" "$T/orig.xml"

reboot
check "medium by default" "$(vol status)" "medium 0"
check "medium leaves the property alone" "$(prop)" ""
check "medium leaves the saved volumes alone" "$(cmp -s "$M308_SETTINGS" "$T/orig.xml" && echo same)" "same"

check "set returns ok" "$(vol set low)" "ok"
check "reboot needed" "$(vol status)" "low 1"
reboot
check "low: twice the steps" "$(prop)" "-n ro.config.media_vol_steps 30"
check "status after the reboot" "$(vol status)" "low 0"
check "more steps: saved volumes not raised" "$(saved volume_music_headset)" "10"

sed -i 's/value="10"/value="24"/' "$M308_SETTINGS"   # turned up while on low
vol set max >/dev/null; reboot
check "max: half the steps" "$(prop)" "-n ro.config.media_vol_steps 8"
check "headphones scaled down (24 of 30 -> 6 of 8)" "$(saved volume_music_headset)" "6"
check "speaker scaled down" "$(saved volume_music_speaker)" "4"
check "not muted by rounding" "$(saved volume_music)" "1"
check "ring volume untouched" "$(saved volume_ring)" "7"
reboot
check "another reboot does not scale again" "$(saved volume_music_headset)" "6"

vol set low >/dev/null; reboot
sed -i 's/name="volume_music_headset" value="[0-9]*"/name="volume_music_headset" value="30"/' "$M308_SETTINGS"
vol restore
check "uninstall: back to the firmware scale" "$(saved volume_music_headset)" "15"

echo 100 > "$T/stock"; rm -rf "$T/data"; vol set max >/dev/null; reboot
check "firmware with its own number of steps" "$(prop)" "-n ro.config.media_vol_steps 50"
check "bad value rejected" "$(vol set loud)" "bad"

echo ""
echo "=== volume.sh test results: $PASS passed, $FAIL failed ==="
[ "$FAIL" -eq 0 ]
