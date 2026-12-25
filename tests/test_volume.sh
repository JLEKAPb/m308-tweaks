#!/usr/bin/env bash
# test_volume.sh - volume.sh starts the wheel helper with the right number of steps (the helper is a stub here)
module_dir="$(cd "$(dirname "${BASH_SOURCE[0]}")/../module" && pwd)"

PASS=0
FAIL=0
T=$(mktemp -d)
trap 'kill $(cat "$T/data/wheel.pid" 2>/dev/null) 2>/dev/null; rm -rf "$T"' EXIT
pass() { PASS=$((PASS+1)); echo "PASS: $1"; }
fail() { FAIL=$((FAIL+1)); echo "FAIL: $1"; }
check() { if [ "$2" = "$3" ]; then pass "$1"; else fail "$1 (got '$2', want '$3')"; fi; }

echo "=== volume.sh tests ==="
# like the real helper: goes to the background and writes its pid; "wheeld" stays in its command line
cat > "$T/wheeld" <<'X'
#!/bin/sh
[ "$1" = idle ] && { while :; do sleep 0.2; done; }
echo "$1 $2" >> "${0%/*}/starts"
sh "$0" idle </dev/null >/dev/null 2>&1 &
echo $! > "$3"
X
chmod +x "$T/wheeld"
export M308_DATA="$T/data" M308_WHEELD="$T/wheeld"
vol() { sh "$module_dir/volume.sh" "$@"; }
pid() { cat "$T/data/wheel.pid" 2>/dev/null; }
alive() { sleep 0.5; grep -q wheeld "/proc/$1/cmdline" 2>/dev/null && echo yes || echo no; }   # a zombie has no cmdline

vol start
check "default by default, nothing running" "$(vol status) $(pid)" "default ok 0 "
check "set faster returns ok" "$(vol set faster)" "ok"
check "2 steps per click" "$(tail -1 "$T/starts")" "2 0"
sleep 0.3
check "status: running" "$(vol status)" "faster ok 0"
old=$(pid)
vol set fastest >/dev/null
check "4 steps per click" "$(tail -1 "$T/starts")" "4 0"
check "the previous helper is stopped" "$(alive "$old")" "no"
old=$(pid)
vol set default >/dev/null
check "default stops the helper" "$(alive "$old")" "no"
check "status: default" "$(vol status)" "default ok 0"
echo fastest > "$T/data/volume.conf"
check "helper not running is reported" "$(vol status)" "fastest stopped 0"
echo low > "$T/data/volume.conf"
check "value of the previous build = default" "$(vol status)" "default ok 0"
check "bad value rejected" "$(vol set loud)" "bad"

vol set default >/dev/null
check "lock returns ok" "$(vol lock 1)" "ok"
sleep 0.3
check "lock alone starts the helper" "$(tail -1 "$T/starts") / $(vol status)" "1 1 / default ok 1"
vol set fastest >/dev/null
check "lock stays with a new speed" "$(tail -1 "$T/starts")" "4 1"
vol set default >/dev/null
old=$(pid)
vol lock 0 >/dev/null
check "no lock, default speed: stopped" "$(alive "$old") $(vol status)" "no default ok 0"
check "bad lock value" "$(vol lock 2)" "bad"

echo ""
echo "=== volume.sh test results: $PASS passed, $FAIL failed ==="
[ "$FAIL" -eq 0 ]
