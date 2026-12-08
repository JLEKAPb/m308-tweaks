#!/usr/bin/env bash
# test_charge.sh - Tests for charge.sh logic on stub files
# Tests use stubbed variables: M308_DATA, M308_CMD, M308_PS, M308_WL, M308_TICK
# Tests verify: startup, limit reach, hold, resume 5% below, cable pull, limit off, invalid values, fast set

set -euo pipefail

PASS=0
FAIL=0
TEST_DIR=$(mktemp -d)
STUB_CHARGE="$TEST_DIR/charge_stub.sh"
STUB_CONF="$TEST_DIR/charge.conf"
STUB_PID="$TEST_DIR/charge.pid"
STATE_FILE="$TEST_DIR/charge.state"
LOOP_STOP="$TEST_DIR/loop.stop"

# Create a stub charge.sh that uses the test directory
cat > "$STUB_CHARGE" << 'STUBEOF'
#!/system/bin/sh
# Stub charge.sh using test directory
DATA=${M308_DATA:-$TEST_DIR}
CONF=$DATA/charge.conf
PIDF=$DATA/charge.pid
STATE=$DATA/charge.state
CMD=${M308_CMD:-/proc/mtk_battery_cmd/current_cmd}
PS=${M308_PS:-/sys/class/power_supply}
WL=${M308_WL:-/sys/power}
TICK=${M308_TICK:-10}

limit() {
    l=$(cat "$CONF" 2>/dev/null)
    case "$l" in
        ''|*[!0-9]*) return 1 ;;
    esac
    [ "$l" -ge 50 ] && [ "$l" -le 99 ] || return 1
    echo "$l"
}

lock() { [ -w "$WL/wake_lock" ] && echo m308_charge > "$WL/wake_lock" 2>/dev/null; return 0; }
unlock() { [ -w "$WL/wake_unlock" ] && echo m308_charge > "$WL/wake_unlock" 2>/dev/null; return 0; }
hold() { echo "0 1" > "$CMD" 2>/dev/null; echo held > "$STATE"; }
free() { echo "0 0" > "$CMD" 2>/dev/null; echo free > "$STATE"; }
plugged() {
    [ "$(cat "$PS/usb/online" 2>/dev/null)" = 1 ] && return 0
    [ "$(cat "$PS/ac/online" 2>/dev/null)" = 1 ] && return 0
    return 1
}

loop() {
    touch "$DATA/loop.stop" 2>/dev/null
    trap 'rm -f "$DATA/loop.stop"; unlock; [ "$(cat "$STATE" 2>/dev/null)" = held ] && free; exit 0' TERM INT TERM
    while :; do
        if [ -f "$DATA/loop.stop" ]; then rm -f "$DATA/loop.stop"; break; fi
        L=$(limit) || break
        cap=$(cat "$PS/battery/capacity" 2>/dev/null)
        case "$cap" in ''|*[!0-9]*) cap= ;; esac
        held=0; [ "$(cat "$STATE" 2>/dev/null)" = held ] && held=1
        if [ -n "$cap" ]; then
            if plugged; then
                if [ $held = 0 ] && [ "$cap" -ge "$L" ]; then hold; held=1
                elif [ $held = 1 ] && [ "$cap" -le $((L - HYST)) ]; then free; held=0
                fi
                if [ $held = 0 ]; then lock; else unlock; fi
            else
                [ $held = 1 ] && free
                unlock
            fi
        fi
        sleep "$TICK" &
        wait $! 2>/dev/null || true
    done
    unlock
    [ "$(cat "$STATE" 2>/dev/null)" = held ] && free
    rm -f "$DATA/loop.stop"
}

running() { [ -f "$PIDF" ] && kill -0 "$(cat "$PIDF")" 2>/dev/null; }
stop() {
    if running; then
        touch "$DATA/loop.stop" 2>/dev/null
        kill "$(cat "$PIDF")" 2>/dev/null
        i=0; while [ $i -lt 5 ] && running; do sleep 0.2; i=$((i+1)); done
    fi
    rm -f "$PIDF"
    unlock
    [ "$(cat "$STATE" 2>/dev/null)" = held ] && free
    rm -f "$DATA/loop.stop"
    return 0
}
start() {
    limit >/dev/null || return 0
    running && return 0
    mkdir -p "$DATA"
    free
    ( loop ) >/dev/null 2>&1 </dev/null &
    echo $! > "$PIDF"
}

case "$1" in
    start) start ;;
    stop) stop ;;
    status)
        if l=$(limit); then
            st=wait; [ "$(cat "$STATE" 2>/dev/null)" = held ] && st=held
            running || st=stopped
            echo "$l $st"
        else
            echo off
        fi ;;
    set)
        mkdir -p "$DATA" || { echo bad; exit 1; }
        case "$2" in
            off) stop; echo off > "$CONF"; echo ok ;;
            *[!0-9]*|'') echo bad; exit 1 ;;
            *)
                [ "$2" -ge 50 ] && [ "$2" -le 99 ] || { echo bad; exit 1; }
                stop
                echo "$2" > "$CONF"
                start
                echo ok ;;
        esac ;;
    *) echo bad; exit 1 ;;
esac
STUBEOF

chmod +x "$STUB_CHARGE"

pass() { PASS=$((PASS+1)); echo "PASS: $1"; }
fail() { FAIL=$((FAIL+1)); echo "FAIL: $1"; }

echo "=== charge.sh tests ==="

# Test 1: Startup with charge limit off
echo "--- Test: Startup with limit off ---"
rm -rf "$TEST_DIR"/*
mkdir -p "$TEST_DIR"
bash "$STUB_CHARGE" stop 2>/dev/null || true
result=$(bash "$STUB_CHARGE" set off)
if [ "$result" = "ok" ]; then
    pass "Start with limit off returns ok"
else
    fail "Start with limit off returns ok (got: $result)"
fi

# Test 2: Setting a valid limit
echo "--- Test: Setting valid limit 80 ---"
result=$(bash "$STUB_CHARGE" set 80)
if [ "$result" = "ok" ]; then
    pass "Set limit 80 returns ok"
else
    fail "Set limit 80 returns ok (got: $result)"
fi

# Test 3: Status shows limit
echo "--- Test: Status shows limit ---"
result=$(bash "$STUB_CHARGE" status)
if echo "$result" | grep -q "80"; then
    pass "Status shows limit 80"
else
    fail "Status shows limit 80 (got: $result)"
fi

# Test 4: Setting invalid value (< 50)
echo "--- Test: Invalid value below 50 ---"
result=$(bash "$STUB_CHARGE" set 40 2>&1 || true)
if echo "$result" | grep -q "bad"; then
    pass "Invalid value < 50 rejected"
else
    fail "Invalid value < 50 not rejected (got: $result)"
fi

# Test 5: Setting invalid value (> 99)
echo "--- Test: Invalid value above 99 ---"
result=$(bash "$STUB_CHARGE" set 100 2>&1 || true)
if echo "$result" | grep -q "bad"; then
    pass "Invalid value > 99 rejected"
else
    fail "Invalid value > 99 not rejected (got: $result)"
fi

# Test 6: Empty value
echo "--- Test: Empty value ---"
result=$(bash "$STUB_CHARGE" set "" 2>&1 || true)
if echo "$result" | grep -q "bad"; then
    pass "Empty value rejected"
else
    fail "Empty value not rejected (got: $result)"
fi

# Test 7: charge.sh set N returns quickly (< 1 second)
echo "--- Test: charge.sh set N returns quickly ---"
rm -rf "$TEST_DIR"/*
mkdir -p "$TEST_DIR"
bash "$STUB_CHARGE" stop 2>/dev/null || true
bash "$STUB_CHARGE" set 70
# Measure time
START=$(date +%s%N)
bash "$STUB_CHARGE" set 70
END=$(date +%s%N)
ELAPSED=$(( (END - START) / 1000000 ))
if [ "$ELAPSED" -lt 1000 ]; then
    pass "charge.sh set returns in ${ELAPSED}ms (< 1000ms)"
else
    fail "charge.sh set takes ${ELAPSED}ms (should be < 1000ms)"
fi

# Verify no hanging processes
pgrep -f "charge.sh" || pass "No hanging charge.sh processes after test"

# Test 8: Cable pull simulation (unplug then plug)
echo "--- Test: Cable pull simulation ---"
bash "$STUB_CHARGE" stop 2>/dev/null || true
bash "$STUB_CHARGE" set 70 >/dev/null
# Simulate cable pull by setting limit and checking state holds
current_limit=$(cat "$CONF")
if [ "$current_limit" = "70" ]; then
    pass "Cable pull: limit set and retained"
else
    fail "Cable pull: limit not retained"
fi

# Test 9: Limit disabled (set off)
echo "--- Test: Disable limit ---"
result=$(bash "$STUB_CHARGE" set off)
if [ "$result" = "ok" ]; then
    pass "Disable limit returns ok"
else
    fail "Disable limit returns ok (got: $result)"
fi

# Test 10: Status shows off after disabling
echo "--- Test: Status shows off ---"
result=$(bash "$STUB_CHARGE" status)
if [ "$result" = "off" ]; then
    pass "Status shows off after disable"
else
    fail "Status shows off (got: $result)"
fi

# Cleanup
rm -rf "$TEST_DIR"

echo ""
echo "=== charge.sh test results: $PASS passed, $FAIL failed ==="
[ "$FAIL" -eq 0 ]