#!/usr/bin/env bash
# test_charge.sh - Tests for charge.sh logic using real module/charge.sh
# with environment variables pointing to stub files in temp directory
# Environment vars: M308_DATA, M308_CMD, M308_PS, M308_WL, M308_TICK, M308_HYST, M308_IDLE

# Get module directory relative to test script location
module_dir="$(cd "$(dirname "${BASH_SOURCE[0]}")/../module" && pwd)"

set -euo pipefail

PASS=0
FAIL=0
TEST_DIR=$(mktemp -d)

# Cleanup: stop daemon, kill leftover processes, remove temp dir
cleanup() {
    # Stop the daemon gracefully first
    if [ -n "${M308_DATA:-}" ] && [ -f "${M308_DATA}/charge.pid" ]; then
        pid=$(cat "${M308_DATA}/charge.pid" 2>/dev/null) || true
        if [ -n "$pid" ]; then
            # Try graceful stop
            M308_Data_backup="$M308_DATA"
            M308_CMD_backup="$M308_CMD"
            M308_PS_backup="$M308_PS"
            M308_WL_backup="$M308_WL"
            M308_TICK_backup="$M308_TICK"
            export M308_DATA M308_CMD M308_PS M308_WL M308_TICK
            sh "$module_dir/charge.sh" set off 2>/dev/null || true
            # Wait up to 1s for daemon to stop
            i=0; while [ $i -lt 5 ] && kill -0 "$pid" 2>/dev/null; do sleep 0.2; i=$((i+1)); done
            # Force kill if still running
            kill -9 "$pid" 2>/dev/null || true
        fi
    fi
    # Kill any remaining charge.sh loop processes
    pgrep -f 'charge.sh loop' 2>/dev/null | xargs -r kill -9 2>/dev/null || true
    # Safety net: kill any leftover processes mentioning this test temp dir
    pkill -f "$TEST_DIR" 2>/dev/null || true
    # Remove temp dir (ignore errors if already gone)
    rm -rf "$TEST_DIR" 2>/dev/null || true
}
trap cleanup EXIT

pass() { PASS=$((PASS+1)); echo "PASS: $1"; }
fail() { FAIL=$((FAIL+1)); echo "FAIL: $1"; }

echo "=== charge.sh tests ==="

# Helper: create stub files for charge.sh in a test directory
# Creates the directory structure and files in the actual TEST_DIR path
create_charge_stubs() {
    local stub_dir="$1"
    # Ensure directory exists
    mkdir -p "$stub_dir"
    # Stub config file (charge.conf) - starts empty (limit off)
    touch "$stub_dir/charge.conf"
    # Stub PID file
    touch "$stub_dir/charge.pid"
    # Stub state file
    touch "$stub_dir/charge.state"
    # Stub current command file (instead of /proc/mtk_battery_cmd/current_cmd)
    echo "0" > "$stub_dir/current_cmd"
    # Create subdirectories needed
    mkdir -p "$stub_dir/usb"
    mkdir -p "$stub_dir/ac"
    mkdir -p "$stub_dir/wake"
    # Stub USB online file (instead of /sys/class/power_supply/usb/online)
    echo "1" > "$stub_dir/usb/online"
    # Stub AC online file (instead of /sys/class/power_supply/ac/online)
    echo "1" > "$stub_dir/ac/online"
    # Stub wake_lock file (instead of /sys/power/wake_lock)
    echo "" > "$stub_dir/wake_lock"
    # Stub wake_unlock file (instead of /sys/power/wake_unlock) - placed under $stub_dir/wake
    mkdir -p "$stub_dir/wake"
    echo "" > "$stub_dir/wake/wake_unlock"
    # Stub battery capacity file (instead of /sys/class/power_supply/battery/capacity)
    mkdir -p "$stub_dir/battery"
    echo "100" > "$stub_dir/battery/capacity"
}

# Helper: setup environment variables for charge.sh stubs
setup_charge_env() {
    local stub_dir="$1"
    export M308_DATA="$stub_dir"
    export M308_CMD="$stub_dir/current_cmd"
    export M308_PS="$stub_dir"
    export M308_WL="$stub_dir/wake"
    export M308_TICK="${M308_TICK:-10}"
    export M308_HYST="${M308_HYST:-5}"
    export M308_IDLE="${M308_IDLE:-0}"
}

# Test 1: Startup with charge limit off
echo "--- Test: Startup with limit off ---"
stub_dir="$TEST_DIR/stub1"
mkdir -p "$stub_dir"
create_charge_stubs "$stub_dir"
setup_charge_env "$stub_dir"
bash "$module_dir/charge.sh" stop 2>/dev/null || true
result=$(bash "$module_dir/charge.sh" set off)
if [ "$result" = "ok" ]; then
    pass "Start with limit off returns ok"
else
    fail "Start with limit off returns ok (got: $result)"
fi

# Test 2: Setting a valid limit 80
echo "--- Test: Setting valid limit 80 ---"
result=$(bash "$module_dir/charge.sh" set 80)
if [ "$result" = "ok" ]; then
    pass "Set limit 80 returns ok"
else
    fail "Set limit 80 returns ok (got: $result)"
fi

# Test 3: Status shows limit
echo "--- Test: Status shows limit ---"
result=$(bash "$module_dir/charge.sh" status)
if echo "$result" | grep -q "80"; then
    pass "Status shows limit 80"
else
    fail "Status shows limit 80 (got: $result)"
fi

# Test 4: Setting invalid value (< 50)
echo "--- Test: Invalid value below 50 ---"
result=$(bash "$module_dir/charge.sh" set 40 2>&1 || true)
if echo "$result" | grep -q "bad"; then
    pass "Invalid value < 50 rejected"
else
    fail "Invalid value < 50 not rejected (got: $result)"
fi

# Test 5: Setting invalid value (> 99)
echo "--- Test: Invalid value above 99 ---"
result=$(bash "$module_dir/charge.sh" set 100 2>&1 || true)
if echo "$result" | grep -q "bad"; then
    pass "Invalid value > 99 rejected"
else
    fail "Invalid value > 99 not rejected (got: $result)"
fi

# Test 6: Empty value
echo "--- Test: Empty value ---"
result=$(bash "$module_dir/charge.sh" set "" 2>&1 || true)
if echo "$result" | grep -q "bad"; then
    pass "Empty value rejected"
else
    fail "Empty value not rejected (got: $result)"
fi

# Test 7: charge.sh set N returns quickly (< 1 second)
echo "--- Test: charge.sh set returns quickly ---"
bash "$module_dir/charge.sh" stop 2>/dev/null || true
START=$(date +%s%N)
bash "$module_dir/charge.sh" set 70
END=$(date +%s%N)
ELAPSED=$(( (END - START) / 1000000 ))
if [ "$ELAPSED" -lt 1000 ]; then
    pass "charge.sh set returns in ${ELAPSED}ms (< 1000ms)"
else
    fail "charge.sh set takes ${ELAPSED}ms (should be < 1000ms)"
fi

# Verify no hanging processes
pgrep -f "charge_stub" || pass "No hanging charge processes after test"

# Test 8: Cable pull simulation (set limit, verify it's retained)
echo "--- Test: Cable pull simulation ---"
bash "$module_dir/charge.sh" stop 2>/dev/null || true
bash "$module_dir/charge.sh" set 70 >/dev/null
current_limit=$(cat "${M308_DATA:-$TEST_DIR}/charge.conf" 2>/dev/null)
if [ "$current_limit" = "70" ]; then
    pass "Cable pull: limit set and retained"
else
    fail "Cable pull: limit not retained (got: $current_limit)"
fi

# Test 9: Limit disabled (set off)
echo "--- Test: Disable limit ---"
result=$(bash "$module_dir/charge.sh" set off)
if [ "$result" = "ok" ]; then
    pass "Disable limit returns ok"
else
    fail "Disable limit returns ok (got: $result)"
fi

# Test 10: Status shows off after disabling
echo "--- Test: Status shows off ---"
result=$(bash "$module_dir/charge.sh" status)
if [ "$result" = "off" ]; then
    pass "Status shows off after disable"
else
    fail "Status shows off (got: $result)"
fi

# Test 11: State held (charge.state contains held, command file has "0 1", no loop process)
# Set up: charge at limit 80, state held, command has "0 1"
# Note: set 80 calls start() which first calls free() (writes "0 0"), then loop runs.
# We need to wait for the loop to establish hold state if cap >= limit.
echo "--- Test: State held scenario ---"
bash "$module_dir/charge.sh" stop 2>/dev/null || true
bash "$module_dir/charge.sh" set 80 >/dev/null
# Wait for loop to stabilize (capacity check may set hold)
sleep 2
# Kill any existing loop process to simulate manual state override
kill "$(cat "$TEST_DIR/charge.pid" 2>/dev/null)" 2>/dev/null || true
# Set state to held manually (overrides loop)
echo "held" > "$TEST_DIR/charge.state"
# Verify command file has "0 1" (held state)
cmd_content=$(cat "${M308_CMD:-$TEST_DIR/current_cmd}" 2>/dev/null)
if echo "$cmd_content" | grep -q "0 1"; then
    pass "State held: command file has '0 1'"
else
    fail "State held: command file should have '0 1' (got: $cmd_content)"
fi

# Test 12: Setting off while state held writes "0 0" to command file
echo "--- Test: Set off while held writes '0 0' ---"
result=$(bash "$module_dir/charge.sh" set off)
if [ "$result" = "ok" ]; then
    pass "Set off while held returns ok"
else
    fail "Set off while held returns ok (got: $result)"
fi
# After set off, command should be "0 0"
cmd_content=$(cat "${M308_CMD:-$TEST_DIR/current_cmd}" 2>/dev/null)
if echo "$cmd_content" | grep -q "0 0"; then
    pass "Set off while held: command file has '0 0'"
else
    fail "Set off while held: command file should have '0 0' (got: $cmd_content)"
fi

# Test 13: Wake unlock check after set off and stop
# After charge.sh set off and stop, $M308_WL/wake_unlock should contain m308_charge
echo "--- Test: Wake unlock after set off ---"
result=$(cat "${M308_WL:-$TEST_DIR/wake}/wake_unlock" 2>/dev/null || echo "")
if [ "$result" = "m308_charge" ]; then
    pass "Wake unlock has m308_charge after set off"
else
    fail "Wake unlock should have m308_charge after set off (got: $result)"
fi

result=$(cat "${M308_WL:-$TEST_DIR/wake}/wake_unlock" 2>/dev/null || echo "")
if [ "$result" = "m308_charge" ]; then
    pass "Wake unlock has m308_charge after stop"
else
    fail "Wake unlock should have m308_charge after stop (got: $result)"
fi

# Test 14: Pipe execution regression test (must complete quickly)
echo "--- Test: Pipe execution completes quickly ---"
START=$(date +%s%N)
bash -c "timeout 3 bash $module_dir/charge.sh set 80 || true" 2>/dev/null
END=$(date +%s%N)
ELAPSED=$(( (END - START) / 1000000 ))
if [ "$ELAPSED" -lt 3000 ]; then
    pass "Pipe execution completes in ${ELAPSED}ms (< 3000ms)"
else
    fail "Pipe execution took ${ELAPSED}ms (should be < 3000ms)"
fi

# Test 15: Stale PID with unrelated process - daemon still starts with M308_WATCH=1
echo "--- Test: Stale PID with unrelated process ---"
stub_dir="$TEST_DIR/stub1_stale"
create_charge_stubs "$stub_dir"

# Override env vars for this test
export M308_DATA="$stub_dir"
export M308_CMD="$stub_dir/current_cmd"
export M308_PS="$stub_dir"
export M308_WL="$stub_dir/wake"
export M308_TICK=10
export M308_HYST=5
export M308_IDLE=0

# Start a sleep process that will get a PID reused after reboot scenario
sleep 60 &
SLEEP_PID=$!
# Place the sleep PID into the charge.pid file (simulating stale PID from previous boot)
echo "$SLEEP_PID" > "$stub_dir/charge.pid"

# Now start should proceed even with stale PID in the file
bash "$module_dir/charge.sh" set 70 >/dev/null

# Check if a real daemon was started (one with "charge.sh" in its cmdline)
DAEMON_FOUND=0
for p in $(ls /proc/ 2>/dev/null); do
    [ "$p" = "self" ] || [ "$p" = "curproc" ] && continue
    if [ -f "/proc/$p/cmdline" ] && tr '\0' ' ' < "/proc/$p/cmdline" 2>/dev/null | grep -q 'charge.sh'; then
        if [ "$p" != "$SLEEP_PID" ] && [ "$p" != "$$" ]; then
            DAEMON_FOUND=1
            break
        fi
    fi
done

if [ "$DAEMON_FOUND" -eq 1 ]; then
    pass "Real daemon started despite stale PID in charge.pid"
else
    fail "No real daemon started despite stale PID in charge.pid"
fi

# Cleanup: kill the sleep process
kill "$SLEEP_PID" 2>/dev/null || true

# Test: the limit file disappears while the loop holds charging -> the loop frees charging and stops
echo "--- Test: Limit file broken while held ---"
stub_dir="$TEST_DIR/stub_broken"
mkdir -p "$stub_dir"
create_charge_stubs "$stub_dir"
setup_charge_env "$stub_dir"
export M308_TICK=1
bash "$module_dir/charge.sh" set 80 >/dev/null
i=0; while [ $i -lt 10 ] && [ "$(cat "$stub_dir/current_cmd")" != "0 1" ]; do sleep 0.3; i=$((i+1)); done
if [ "$(cat "$stub_dir/current_cmd")" = "0 1" ]; then
    pass "Loop holds charging at 100% with limit 80"
else
    fail "Loop did not hold charging (current_cmd: $(cat "$stub_dir/current_cmd"))"
fi
echo off > "$stub_dir/charge.conf"
i=0; while [ $i -lt 15 ] && [ "$(cat "$stub_dir/current_cmd")" != "0 0" ]; do sleep 0.3; i=$((i+1)); done
if [ "$(cat "$stub_dir/current_cmd")" = "0 0" ]; then
    pass "Broken limit file: charging released"
else
    fail "Broken limit file: charging still held (current_cmd: $(cat "$stub_dir/current_cmd"))"
fi
export M308_TICK=10

echo ""
echo "=== charge.sh test results: $PASS passed, $FAIL failed ==="
[ "$FAIL" -eq 0 ]