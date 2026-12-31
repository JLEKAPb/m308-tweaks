#!/usr/bin/env bash
# test_screen.sh - screen.sh with fake logcat and wm
module_dir="$(cd "$(dirname "${BASH_SOURCE[0]}")/../module" && pwd)"

PASS=0
FAIL=0
T=$(mktemp -d)
trap 'p=$(cat "$T/data/screen.pid" 2>/dev/null); [ -n "$p" ] && kill -TERM -$p 2>/dev/null; rm -rf "$T"' EXIT
pass() { PASS=$((PASS+1)); echo "PASS: $1"; }
fail() { FAIL=$((FAIL+1)); echo "FAIL: $1"; }
check() { if [ "$2" = "$3" ]; then pass "$1"; else fail "$1 (got '$2', want '$3')"; fi; }

echo "=== screen.sh tests ==="
mkdir -p "$T/bin" "$T/data"
# two wakes right after each other, each logging the "on" of both tags
cat > "$T/bin/logcat" <<X
#!/bin/sh
echo 'I/screen_toggled(  854): 0'
echo 'I/power_screen_state(  854): [0,2,0,0]'
echo 'I/screen_toggled(  854): 1'
echo 'I/power_screen_state(  854): [1,0,0,0]'
echo 'I/screen_toggled(  854): 0'
echo 'I/screen_toggled(  854): 1'
echo 'I/power_screen_state(  854): [1,0,0,0]'
sleep 30
X
printf '#!/bin/sh\necho "$*" >> "%s/calls"\n' "$T" > "$T/bin/wm"
chmod +x "$T/bin"/*
export PATH="$T/bin:$PATH" M308_DATA="$T/data" M308_SCREEN_DELAY=0
scr() { sh "$module_dir/screen.sh" "$@"; }
calls() { cat "$T/calls" 2>/dev/null | tr '\n' ';'; }

check "on by default, not started yet" "$(scr status)" "1 stopped"
scr start; sleep 1
check "running" "$(scr status)" "1 ok"
check "one redraw per wake, also a quick second one" "$(calls)" "overscan reset;overscan 0,0,0,1;overscan reset;overscan 0,0,0,1;overscan reset;"
pid=$(cat "$T/data/screen.pid")
check "switch off" "$(scr set 0)" "ok"
sleep 0.5
check "off state" "$(scr status)" "0 ok"
check "watcher and its logcat are gone" "$(ps -eo pgid,stat | awk -v g="$pid" '$1 == g && $2 !~ /^Z/' | wc -l | tr -d ' ')" "0"
check "bad value" "$(scr set 2)" "bad"

echo "=== Results: $PASS passed, $FAIL failed ==="
[ "$FAIL" -eq 0 ]
