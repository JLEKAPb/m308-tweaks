#!/usr/bin/env bash
# test_power.sh - Tests for power.sh logic on stub files

set -euo pipefail

PASS=0
FAIL=0
TEST_DIR=$(mktemp -d)

STUB_POWER="$TEST_DIR/power_stub.sh"
STUB_CONF="$TEST_DIR/power.conf"
CPUS_DIR="$TEST_DIR/cpu"
mkdir -p "$CPUS_DIR/cpu0/cpufreq" "$CPUS_DIR/cpu1/cpufreq" "$CPUS_DIR/cpu2/cpufreq" "$CPUS_DIR/cpu3/cpufreq"

# Create stub CPU files
for cpu in 0 1 2 3; do
    echo "1500000" > "$CPUS_DIR/cpu$cpu/cpufreq/cpuinfo_max_freq"
    echo "500000" > "$CPUS_DIR/cpu$cpu/cpufreq/cpuinfo_min_freq"
    echo "interactive" > "$CPUS_DIR/cpu$cpu/cpufreq/scaling_governor"
    echo "1500000" > "$CPUS_DIR/cpu$cpu/cpufreq/scaling_max_freq"
    echo "500000" > "$CPUS_DIR/cpu$cpu/cpufreq/scaling_min_freq"
    echo "1000000" > "$CPUS_DIR/cpu$cpu/cpufreq/scaling_cur_freq"
done

# PPM policy file
echo "[0] PPM_POLICY_LCM_OFF enabled" > "$TEST_DIR/ppm_policy"

cat > "$STUB_POWER" << 'STUBEOF'
#!/system/bin/sh
DATA=${M308_DATA:-$TEST_DIR}
CONF=$DATA/power.conf
DEFAULT="default"
CPUS=${M308_CPU:-$TEST_DIR/cpu}

gov_for() {
    case "$1" in
        battery) echo powersave ;;
        default) echo interactive ;;
        performance) echo performance ;;
        *) return 1 ;;
    esac
}

load() {
    CUR=$(cat "$CONF" 2>/dev/null)
    gov_for "$CUR" >/dev/null || CUR=$DEFAULT
}

apply_gov() {
    g=$(gov_for "$1") || return 1
    pf=${M308_PPM:-$TEST_DIR/ppm_policy}
    idx=$(sed -n 's/^\[\([0-9]*\)\] PPM_POLICY_LCM_OFF.*/\1/p' "$pf" 2>/dev/null)
    if [ -n "$idx" ]; then
        if [ "$1" = battery ]; then echo "$idx 0" > "$pf" 2>/dev/null; else echo "$idx 1" > "$pf" 2>/dev/null; fi
    fi
    for cpu in $CPUS/cpu[0-9]*; do
        d=$cpu/cpufreq
        [ -f "$d/scaling_governor" ] || continue
        chmod 644 "$d/scaling_governor" "$d/scaling_max_freq" "$d/scaling_min_freq" 2>/dev/null
        echo "$g" > "$d/scaling_governor" 2>/dev/null
        if [ "$1" = battery ]; then
            low=$(cat "$d/cpuinfo_min_freq" 2>/dev/null)
            [ -n "$low" ] || low=$(cat "$d/scaling_min_freq" 2>/dev/null)
            if [ -n "$low" ]; then
                echo "$low" > "$d/scaling_min_freq" 2>/dev/null
                echo "$low" > "$d/scaling_max_freq" 2>/dev/null
            fi
        else
            hi=$(cat "$d/cpuinfo_max_freq" 2>/dev/null)
            [ -n "$hi" ] && echo "$hi" > "$d/scaling_max_freq" 2>/dev/null
        fi
    done
}

start() {
    load
    [ "$CUR" = "default" ] && return 0
    ( sleep 0.1; load; [ "$CUR" = "default" ] && exit 0; apply_gov "$CUR" ) >/dev/null 2>&1 </dev/null &
}

case "$1" in
    start) start ;;
    status)
        load
        live=$(cat $CPUS/cpu0/cpufreq/scaling_governor 2>/dev/null)
        freq=$(cat $CPUS/cpu0/cpufreq/scaling_cur_freq 2>/dev/null)
        [ -z "$live" ] && live="-"
        [ -z "$freq" ] && freq="0"
        echo "$CUR $live $freq" ;;
    set)
        gov_for "$2" >/dev/null || { echo bad; exit 1; }
        mkdir -p "$DATA" && echo "$2" > "$CONF" || { echo bad; exit 1; }
        apply_gov "$2" || { echo bad; exit 1; }
        echo ok ;;
    *)
        echo bad; exit 1 ;;
esac
STUBEOF

chmod +x "$STUB_POWER"

pass() { PASS=$((PASS+1)); echo "PASS: $1"; }
fail() { FAIL=$((FAIL+1)); echo "FAIL: $1"; }

echo "=== power.sh tests ==="

# Test 1: Default status
echo "--- Test: Default status ---"
rm -rf "$TEST_DIR"/power.conf
result=$(bash "$STUB_POWER" status)
if echo "$result" | grep -q "default interactive"; then
    pass "Default status shows default interactive"
else
    fail "Default status (got: $result)"
fi

# Test 2: Set battery profile
echo "--- Test: Set battery profile ---"
result=$(bash "$STUB_POWER" set battery)
if [ "$result" = "ok" ]; then
    pass "Set battery returns ok"
else
    fail "Set battery returns ok (got: $result)"
fi

# Test 3: Verify battery governor applied
echo "--- Test: Battery governor applied ---"
gov=$(cat "$CPUS_DIR/cpu0/cpufreq/scaling_governor")
if [ "$gov" = "powersave" ]; then
    pass "Battery sets powersave governor"
else
    fail "Battery governor (got: $gov)"
fi

# Test 4: Verify battery freq capped
echo "--- Test: Battery frequency capped ---"
maxf=$(cat "$CPUS_DIR/cpu0/cpufreq/scaling_max_freq")
minf=$(cat "$CPUS_DIR/cpu0/cpufreq/scaling_min_freq")
if [ "$maxf" = "500000" ] && [ "$minf" = "500000" ]; then
    pass "Battery caps frequency to min"
else
    fail "Battery freq cap (max: $maxf, min: $minf)"
fi

# Test 5: Set performance profile
echo "--- Test: Set performance profile ---"
result=$(bash "$STUB_POWER" set performance)
if [ "$result" = "ok" ]; then
    pass "Set performance returns ok"
else
    fail "Set performance returns ok (got: $result)"
fi

# Test 6: Verify performance governor
echo "--- Test: Performance governor applied ---"
gov=$(cat "$CPUS_DIR/cpu0/cpufreq/scaling_governor")
if [ "$gov" = "performance" ]; then
    pass "Performance sets performance governor"
else
    fail "Performance governor (got: $gov)"
fi

# Test 7: Verify performance freq uncapped
echo "--- Test: Performance frequency uncapped ---"
maxf=$(cat "$CPUS_DIR/cpu0/cpufreq/scaling_max_freq")
if [ "$maxf" = "1500000" ]; then
    pass "Performance restores max frequency"
else
    fail "Performance freq (got: $maxf)"
fi

# Test 8: Set default profile
echo "--- Test: Set default profile ---"
result=$(bash "$STUB_POWER" set default)
if [ "$result" = "ok" ]; then
    pass "Set default returns ok"
else
    fail "Set default returns ok (got: $result)"
fi

# Test 9: Invalid profile
echo "--- Test: Invalid profile ---"
result=$(bash "$STUB_POWER" set invalid 2>&1 || true)
if echo "$result" | grep -q "bad"; then
    pass "Invalid profile rejected"
else
    fail "Invalid profile not rejected (got: $result)"
fi

# Test 10: Status after setting
echo "--- Test: Status reflects current profile ---"
bash "$STUB_POWER" set battery >/dev/null
result=$(bash "$STUB_POWER" status)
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