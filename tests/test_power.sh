#!/usr/bin/env bash
# test_power.sh - Tests for power.sh logic using real module/power.sh
# with environment variables pointing to stub files in temp directory
# Environment vars: M308_CPU, M308_DATA, M308_PPM, M308_TICK, M308_ROUNDS

# Get module directory relative to test script location
module_dir="$(cd "$(dirname "${BASH_SOURCE[0]}")/../module" && pwd)"

set -euo pipefail

PASS=0
FAIL=0
TEST_DIR=$(mktemp -d)

# Cleanup: stop any running power.sh watchers and remove temp dir
cleanup() {
    # Stop any running watchloop using PID file
    if [ -n "${M308_DATA:-}" ] && [ -f "${M308_DATA}/power.pid" ]; then
        pid=$(cat "${M308_DATA}/power.pid" 2>/dev/null) || true
        if [ -n "$pid" ]; then
            kill -9 "$pid" 2>/dev/null || true
        fi
    fi
    # Also kill any remaining power.sh watcher processes
    pgrep -f 'power.sh watchloop' 2>/dev/null | xargs -r kill -9 2>/dev/null || true
    # Remove temp dir (ignore errors if already gone)
    rm -rf "$TEST_DIR" 2>/dev/null || true
}
trap cleanup EXIT

pass() { PASS=$((PASS+1)); echo "PASS: $1"; }
fail() { FAIL=$((FAIL+1)); echo "FAIL: $1"; }

echo "=== power.sh tests ==="

# Helper: create stub files for power.sh in a test directory
# Structure matches power.sh expectations: M308_CPU -> $stub_dir/cpu/cpu0/cpufreq
create_power_stubs() {
    local stub_dir="$1"
    # Create CPU subdirectory structure matching M308_CPU env var
    mkdir -p "$stub_dir/cpu/cpu0/cpufreq" "$stub_dir/cpu/cpu1/cpufreq" "$stub_dir/cpu/cpu2/cpufreq" "$stub_dir/cpu/cpu3/cpufreq"
    mkdir -p "$stub_dir/cpu/cpu0" "$stub_dir/cpu/cpu1" "$stub_dir/cpu/cpu2" "$stub_dir/cpu/cpu3"

    # Create CPU files for all CPUs (under $stub_dir/cpu/cpuN/)
    for cpu in 0 1 2 3; do
        echo "1500000" > "$stub_dir/cpu/cpu$cpu/cpufreq/cpuinfo_max_freq"
        echo "500000" > "$stub_dir/cpu/cpu$cpu/cpufreq/cpuinfo_min_freq"
        echo "interactive" > "$stub_dir/cpu/cpu$cpu/cpufreq/scaling_governor"
        echo "1500000" > "$stub_dir/cpu/cpu$cpu/cpufreq/scaling_max_freq"
        echo "500000" > "$stub_dir/cpu/cpu$cpu/cpufreq/scaling_min_freq"
        echo "1000000" > "$stub_dir/cpu/cpu$cpu/cpufreq/scaling_cur_freq"
    done

    # PPM policy file
    echo "[0] PPM_POLICY_LCM_OFF enabled" > "$stub_dir/ppm_policy"

    # Power conf file (starts as "default")
    echo "default" > "$stub_dir/power.conf"
}

# Helper: setup environment variables for power.sh stubs
setup_power_env() {
    local stub_dir="$1"
    export M308_DATA="$stub_dir"
    export M308_CPU="$stub_dir/cpu"
    export M308_PPM="$stub_dir/ppm_policy"
    export M308_PPMDIR="${stub_dir}/ppm_policy_dir"
    export M308_TICK="${M308_TICK:-15}"
    export M308_ROUNDS="${M308_ROUNDS:-20}"
}

# Helper: create PPM userlimit stubs
create_ppm_stubs() {
    local stub_dir="$1"
    mkdir -p "$stub_dir/ppm_policy_dir"
    # Create userlimit files (empty initially, power.sh will write to them)
    echo "" > "$stub_dir/ppm_policy_dir/userlimit_max_cpu_core"
    echo "" > "$stub_dir/ppm_policy_dir/userlimit_max_cpu_freq"
}

# Test 1: Default status
echo "--- Test: Default status ---"
stub_dir="$TEST_DIR/stub1"
create_power_stubs "$stub_dir"
setup_power_env "$stub_dir"
result=$(bash "$module_dir/power.sh" status)
if echo "$result" | grep -q "default interactive"; then
    pass "Default status shows default interactive"
else
    fail "Default status (got: $result)"
fi

# Test 2: Set battery profile
echo "--- Test: Set battery profile ---"
result=$(bash "$module_dir/power.sh" set battery)
if [ "$result" = "ok" ]; then
    pass "Set battery returns ok"
else
    fail "Set battery returns ok (got: $result)"
fi

# Test 3: Verify battery governor applied
echo "--- Test: Battery governor applied ---"
gov=$(cat "$stub_dir/cpu/cpu0/cpufreq/scaling_governor")
if [ "$gov" = "powersave" ]; then
    pass "Battery sets powersave governor"
else
    fail "Battery governor (got: $gov)"
fi

# Test 4: Verify battery freq capped
echo "--- Test: Battery frequency capped ---"
maxf=$(cat "$stub_dir/cpu/cpu0/cpufreq/scaling_max_freq")
minf=$(cat "$stub_dir/cpu/cpu0/cpufreq/scaling_min_freq")
if [ "$maxf" = "500000" ] && [ "$minf" = "500000" ]; then
    pass "Battery caps frequency to min"
else
    fail "Battery freq cap (max: $maxf, min: $minf)"
fi

# Test 5: Set performance profile
echo "--- Test: Set performance profile ---"
result=$(bash "$module_dir/power.sh" set performance)
if [ "$result" = "ok" ]; then
    pass "Set performance returns ok"
else
    fail "Set performance returns ok (got: $result)"
fi

# Test 6: Verify performance governor
echo "--- Test: Performance governor applied ---"
gov=$(cat "$stub_dir/cpu/cpu0/cpufreq/scaling_governor")
if [ "$gov" = "performance" ]; then
    pass "Performance sets performance governor"
else
    fail "Performance governor (got: $gov)"
fi

# Test 7: Verify performance freq uncapped
echo "--- Test: Performance frequency uncapped ---"
maxf=$(cat "$stub_dir/cpu/cpu0/cpufreq/scaling_max_freq")
if [ "$maxf" = "1500000" ]; then
    pass "Performance restores max frequency"
else
    fail "Performance freq (got: $maxf)"
fi

# Test 8: Set default profile
echo "--- Test: Set default profile ---"
result=$(bash "$module_dir/power.sh" set default)
if [ "$result" = "ok" ]; then
    pass "Set default returns ok"
else
    fail "Set default returns ok (got: $result)"
fi

# Test 9: Invalid profile
echo "--- Test: Invalid profile ---"
result=$(bash "$module_dir/power.sh" set invalid 2>&1 || true)
if echo "$result" | grep -q "bad"; then
    pass "Invalid profile rejected"
else
    fail "Invalid profile not rejected (got: $result)"
fi

# Test 10: Status after setting
echo "--- Test: Status reflects current profile ---"
bash "$module_dir/power.sh" set battery >/dev/null
result=$(bash "$module_dir/power.sh" status)
if echo "$result" | grep -q "battery"; then
    pass "Status shows current profile"
else
    fail "Status doesn't show profile (got: $result)"
fi

# === NEW: PPM user limit tests ===

# Test 11: Set battery - userlimit_max_cpu_core gets "1 0" and freq gets "0 156000" and "1 871000"
echo "--- Test: Set battery PPM user limits ---"
stub_dir="$TEST_DIR/stub1_ppm"
mkdir -p "$stub_dir/ppm_policy_dir"
# Create cpu0..3 with min 156000 / max 1001000, plus cpu5 with min 871000 / max 1508000
for cpu in 0 1 2 3; do
    mkdir -p "$stub_dir/cpu/cpu$cpu/cpufreq"
    echo "1001000" > "$stub_dir/cpu/cpu$cpu/cpufreq/cpuinfo_max_freq"
    echo "156000" > "$stub_dir/cpu/cpu$cpu/cpufreq/cpuinfo_min_freq"
    echo "interactive" > "$stub_dir/cpu/cpu$cpu/cpufreq/scaling_governor"
    echo "1001000" > "$stub_dir/cpu/cpu$cpu/cpufreq/scaling_max_freq"
    echo "156000" > "$stub_dir/cpu/cpu$cpu/cpufreq/scaling_min_freq"
    echo "500000" > "$stub_dir/cpu/cpu$cpu/cpufreq/scaling_cur_freq"
done
mkdir -p "$stub_dir/cpu/cpu5/cpufreq"
echo "1508000" > "$stub_dir/cpu/cpu5/cpufreq/cpuinfo_max_freq"
echo "871000" > "$stub_dir/cpu/cpu5/cpufreq/cpuinfo_min_freq"
echo "interactive" > "$stub_dir/cpu/cpu5/cpufreq/scaling_governor"
echo "1508000" > "$stub_dir/cpu/cpu5/cpufreq/scaling_max_freq"
echo "871000" > "$stub_dir/cpu/cpu5/cpufreq/scaling_min_freq"
echo "1000000" > "$stub_dir/cpu/cpu5/cpufreq/scaling_cur_freq"

echo "[0] PPM_POLICY_LCM_OFF enabled" > "$stub_dir/ppm_policy"
echo "default" > "$stub_dir/power.conf"

# Create userlimit files
echo "" > "$stub_dir/ppm_policy_dir/userlimit_max_cpu_core"
echo "" > "$stub_dir/ppm_policy_dir/userlimit_max_cpu_freq"

# Override env vars for this test
export M308_DATA="$stub_dir"
export M308_CPU="$stub_dir/cpu"
export M308_PPM="$stub_dir/ppm_policy"
export M308_PPMDIR="$stub_dir/ppm_policy_dir"
export M308_TICK="${M308_TICK:-15}"
export M308_ROUNDS="${M308_ROUNDS:-1}"

result=$(bash "$module_dir/power.sh" set battery)
if [ "$result" = "ok" ]; then
    pass "Set battery returns ok with PPM stubs"
else
    fail "Set battery returns ok (got: $result)"
fi

# Check userlimit_max_cpu_core last line is "1 0"
core_val=$(cat "$stub_dir/ppm_policy_dir/userlimit_max_cpu_core" 2>/dev/null || echo "")
core_last=$(echo "$core_val" | tail -1 || echo "")
if [ "$core_last" = "1 0" ]; then
    pass "userlimit_max_cpu_core last line is '1 0'"
else
    fail "userlimit_max_cpu_core last line should be '1 0' (got: $core_last)"
fi

# Check userlimit_max_cpu_freq received "1 871000"
freq_val=$(cat "$stub_dir/ppm_policy_dir/userlimit_max_cpu_freq" 2>/dev/null || echo "")
if echo "$freq_val" | grep -q "1 871000"; then
    pass "userlimit_max_cpu_freq received '1 871000'"
else
    fail "userlimit_max_cpu_freq missing '1 871000' (got: $freq_val)"
fi

# Test 12: Set default after battery - userlimit_max_cpu_core has "1 -1", freq received "0 -1" and "1 -1", scaling_max_freq back to 1001000
echo "--- Test: Set default after battery PPM limits ---"
result=$(bash "$module_dir/power.sh" set default)
if [ "$result" = "ok" ]; then
    pass "Set default returns ok after battery"
else
    fail "Set default returns ok (got: $result)"
fi

core_val=$(cat "$stub_dir/ppm_policy_dir/userlimit_max_cpu_core" 2>/dev/null || echo "")
core_last=$(echo "$core_val" | tail -1 || echo "")
if [ "$core_last" = "1 -1" ]; then
    pass "userlimit_max_cpu_core last line is '1 -1' after default"
else
    fail "userlimit_max_cpu_core last line should be '1 -1' (got: $core_last)"
fi

freq_val=$(cat "$stub_dir/ppm_policy_dir/userlimit_max_cpu_freq" 2>/dev/null || echo "")
if echo "$freq_val" | grep -q "1 -1"; then
    pass "userlimit_max_cpu_freq received '1 -1' after default"
else
    fail "userlimit_max_cpu_freq missing '1 -1' values (got: $freq_val)"
fi

maxf=$(cat "$stub_dir/cpu/cpu0/cpufreq/scaling_max_freq" 2>/dev/null)
if [ "$maxf" = "1001000" ]; then
    pass "scaling_max_freq restored to 1001000 after default"
else
    fail "scaling_max_freq should be 1001000 (got: $maxf)"
fi

# Test 13: Set performance - same reset as default
echo "--- Test: Set performance PPM limits reset ---"
result=$(bash "$module_dir/power.sh" set performance)
if [ "$result" = "ok" ]; then
    pass "Set performance returns ok"
else
    fail "Set performance returns ok (got: $result)"
fi

core_val=$(cat "$stub_dir/ppm_policy_dir/userlimit_max_cpu_core" 2>/dev/null || echo "")
core_last=$(echo "$core_val" | tail -1 || echo "")
if [ "$core_last" = "1 -1" ]; then
    pass "userlimit_max_cpu_core last line is '1 -1' after performance"
else
    fail "userlimit_max_cpu_core should be '1 -1' (got: $core_last)"
fi

# Test 14: Non-existing M308_PPMDIR - set battery still prints ok and exits 0
echo "--- Test: Non-existing M308_PPMDIR set battery ---"
export M308_PPMDIR="/nonexistent/ppm/policy/dir"
result=$(bash "$module_dir/power.sh" set battery)
if [ "$result" = "ok" ]; then
    pass "Set battery ok with non-existing M308_PPMDIR"
else
    fail "Set battery ok (got: $result)"
fi

# Test 15: Watcher with M308_WATCH=1 M308_ROUNDS=2 M308_TICK=1 - returns in under 1s and prints ok, no watcher process after ~4s and power.pid gone/dead
echo "--- Test: Watcher with M308_WATCH=1 ---"
stub_dir="$TEST_DIR/stub1_watch"
mkdir -p "$stub_dir/ppm_policy_dir"
for cpu in 0 1 2 3; do
    mkdir -p "$stub_dir/cpu/cpu$cpu/cpufreq"
    echo "1001000" > "$stub_dir/cpu/cpu$cpu/cpufreq/cpuinfo_max_freq"
    echo "156000" > "$stub_dir/cpu/cpu$cpu/cpufreq/cpuinfo_min_freq"
    echo "interactive" > "$stub_dir/cpu/cpu$cpu/cpufreq/scaling_governor"
    echo "1001000" > "$stub_dir/cpu/cpu$cpu/cpufreq/scaling_max_freq"
    echo "156000" > "$stub_dir/cpu/cpu$cpu/cpufreq/scaling_min_freq"
    echo "500000" > "$stub_dir/cpu/cpu$cpu/cpufreq/scaling_cur_freq"
done
echo "[0] PPM_POLICY_LCM_OFF enabled" > "$stub_dir/ppm_policy"
echo "default" > "$stub_dir/power.conf"

export M308_DATA="$stub_dir"
export M308_CPU="$stub_dir/cpu"
export M308_PPM="$stub_dir/ppm_policy"
export M308_PPMDIR="$stub_dir/ppm_policy_dir"
export M308_TICK=1
export M308_ROUNDS=2
export M308_WATCH=1

START=$(date +%s%N)
result=$(bash "$module_dir/power.sh" set battery | cat)
END=$(date +%s%N)
ELAPSED=$(( (END - START) / 1000000 ))

if [ "$ELAPSED" -lt 1000 ] && [ "$result" = "ok" ]; then
    pass "set battery | cat returns in ${ELAPSED}ms (< 1000ms) with M308_WATCH=1"
else
    fail "set battery | cat takes ${ELAPSED}ms or returns bad (got: $result)"
fi

sleep 4

# Check no watcher process for temp dir remains
if pgrep -f "$stub_dir" >/dev/null 2>&1; then
    fail "Watcher process still running for $stub_dir"
else
    pass "No watcher process for temp dir after ~4s"
fi

if [ -f "$stub_dir/power.pid" ]; then
    pid=$(cat "$stub_dir/power.pid" 2>/dev/null || true)
    if [ -n "$pid" ] && kill -0 "$pid" 2>/dev/null; then
        fail "power.pid process $pid is still alive"
    else
        pass "power.pid points to dead process or is stale"
    fi
else
    pass "power.pid file is gone"
fi

# Test 16: Stale PID with unrelated process - watcher still starts with M308_WATCH=1
echo "--- Test: Stale PID with unrelated process ---"
stub_dir="$TEST_DIR/stub1_stale"
mkdir -p "$stub_dir/ppm_policy_dir"
for cpu in 0 1 2 3; do
    mkdir -p "$stub_dir/cpu/cpu$cpu/cpufreq"
    echo "1001000" > "$stub_dir/cpu/cpu$cpu/cpufreq/cpuinfo_max_freq"
    echo "156000" > "$stub_dir/cpu/cpu$cpu/cpufreq/cpuinfo_min_freq"
    echo "interactive" > "$stub_dir/cpu/cpu$cpu/cpufreq/scaling_governor"
    echo "1001000" > "$stub_dir/cpu/cpu$cpu/cpufreq/scaling_max_freq"
    echo "156000" > "$stub_dir/cpu/cpu$cpu/cpufreq/scaling_min_freq"
    echo "500000" > "$stub_dir/cpu/cpu$cpu/cpufreq/scaling_cur_freq"
done
echo "[0] PPM_POLICY_LCM_OFF enabled" > "$stub_dir/ppm_policy"
echo "default" > "$stub_dir/power.conf"

export M308_DATA="$stub_dir"
export M308_CPU="$stub_dir/cpu"
export M308_PPM="$stub_dir/ppm_policy"
export M308_PPMDIR="$stub_dir/ppm_policy_dir"
export M308_TICK=1
export M308_ROUNDS=2
export M308_WATCH=1

# Start a sleep process that will get a PID reused after reboot scenario
sleep 60 &
SLEEP_PID=$!
# Place the sleep PID into the power.pid file (simulating stale PID from previous boot)
mkdir -p "$stub_dir"
echo "$SLEEP_PID" > "$stub_dir/power.pid"

# Now start should detect the stale PID does NOT have "power.sh" in cmdline,
# and should start a real watcher anyway (because M308_WATCH=1)
bash "$module_dir/power.sh" set battery >/dev/null

# Check if a real watcher was started (one with "power.sh" in cmdline)
WATCHER_FOUND=0
# Look through /proc for a power.sh process (excluding the sleep we started)
for p in $(ls /proc/ 2>/dev/null); do
    [ "$p" = "self" ] || [ "$p" = "curproc" ] && continue
    if [ -f "/proc/$p/cmdline" ] && tr '\0' ' ' < "/proc/$p/cmdline" 2>/dev/null | grep -q 'power.sh'; then
        if [ "$p" != "$SLEEP_PID" ]; then
            WATCHER_FOUND=1
            break
        fi
    fi
done

if [ "$WATCHER_FOUND" -eq 1 ]; then
    pass "Real watcher started despite stale PID in power.pid"
else
    fail "No real watcher started despite M308_WATCH=1 and stale PID"
fi

# Cleanup: kill the sleep process
kill "$SLEEP_PID" 2>/dev/null || true

# Cleanup
rm -rf "$TEST_DIR"

echo ""
echo "=== power.sh test results: $PASS passed, $FAIL failed ==="
[ "$FAIL" -eq 0 ]