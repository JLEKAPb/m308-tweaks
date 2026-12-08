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
    export M308_TICK="${M308_TICK:-15}"
    export M308_ROUNDS="${M308_ROUNDS:-20}"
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

# Cleanup
rm -rf "$TEST_DIR"

echo ""
echo "=== power.sh test results: $PASS passed, $FAIL failed ==="
[ "$FAIL" -eq 0 ]