#!/usr/bin/env bash
# test_extras.sh - battery.sh and headphones.sh with fake sysfs and fake Android commands
module_dir="$(cd "$(dirname "${BASH_SOURCE[0]}")/../module" && pwd)"

PASS=0
FAIL=0
T=$(mktemp -d)
trap 'p=$(cat "$T/data/headphones.pid" 2>/dev/null); [ -n "$p" ] && kill -TERM -$p 2>/dev/null; rm -rf "$T"' EXIT
pass() { PASS=$((PASS+1)); echo "PASS: $1"; }
fail() { FAIL=$((FAIL+1)); echo "FAIL: $1"; }
check() { if [ "$2" = "$3" ]; then pass "$1"; else fail "$1 (got '$2', want '$3')"; fi; }

echo "=== battery.sh and headphones.sh tests ==="
mkdir -p "$T/bat" "$T/bin" "$T/input/event0/device" "$T/data"
echo 99 > "$T/bat/capacity"; echo Discharging > "$T/bat/status"; echo 90600 > "$T/bat/current_now"
echo 3986000 > "$T/bat/voltage_now"; echo 250 > "$T/bat/temp"
check "battery info" "$(M308_BATTERY=$T/bat sh "$module_dir/battery.sh" info)" "99 Discharging 90 3986 250"
check "no battery node" "$(M308_BATTERY=$T/none sh "$module_dir/battery.sh" info)" "none"

echo ACCDET > "$T/input/event0/device/name"
# getevent gives the next line of "events", then blocks
cat > "$T/bin/getevent" <<X
#!/bin/sh
if [ -s "$T/events" ]; then head -n 1 "$T/events"; sed -i 1d "$T/events"; else sleep 30; fi
X
cat > "$T/bin/cmd" <<X
#!/bin/sh
printf 'priority=0\ncom.maxmpz.audioplayer/.StartupActivity\n'
X
printf '#!/bin/sh\necho "am $*" >> "%s/calls"\n' "$T" > "$T/bin/am"
printf '#!/bin/sh\necho "input $*" >> "%s/calls"\n' "$T" > "$T/bin/input"
chmod +x "$T/bin"/*
export PATH="$T/bin:$PATH" M308_DATA="$T/data" M308_INPUT="$T/input"
hp() { sh "$module_dir/headphones.sh" "$@"; }
pid() { cat "$T/data/headphones.pid" 2>/dev/null; }
calls() { cat "$T/calls" 2>/dev/null | tr '\n' ';'; }

hp start
check "nothing by default, nothing running" "$(hp status) $(pid)" "none ok "
# unplug, separator, plug
printf '0005 0002 00000000\n0000 0000 00000000\n0005 0002 00000001\n' > "$T/events"
check "set play" "$(hp set play)" "ok"
sleep 3.5
check "watcher running" "$(hp status)" "play ok"
check "plug opens Poweramp and plays, once" "$(calls)" "am start -n com.maxmpz.audioplayer/.StartupActivity;input keyevent 126;"
old=$(pid)
rm "$T/calls"; printf '0005 0002 00000001\n' > "$T/events"
hp set open >/dev/null; sleep 1
check "open does not press play" "$(calls)" "am start -n com.maxmpz.audioplayer/.StartupActivity;"
sleep 0.3
check "previous watcher stopped" "$(grep -q headphones /proc/$old/cmdline 2>/dev/null && echo yes || echo no)" "no"
old=$(pid)
hp set none >/dev/null; sleep 0.3
check "none stops the watcher" "$(grep -q headphones /proc/$old/cmdline 2>/dev/null && echo yes || echo no)" "no"
check "bad value rejected" "$(hp set loud)" "bad"

echo ""
echo "=== extras test results: $PASS passed, $FAIL failed ==="
[ "$FAIL" -eq 0 ]
