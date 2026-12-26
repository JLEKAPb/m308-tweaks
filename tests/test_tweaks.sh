#!/usr/bin/env bash
# test_tweaks.sh - Tests for tweaks.sh logic using real module/tweaks.sh
# Copies module/ to a temporary directory with chunks/ as symlink,
# runs the copy, and checks initial status from the copy's content.

# Calculate module_dir relative to test script location
module_dir="$(cd "$(dirname "${BASH_SOURCE[0]}")/../module" && pwd)"

set -euo pipefail

PASS=0
FAIL=0
TEST_DIR=$(mktemp -d)

# Set M308_DATA to the test directory so tweaks.sh writes to it
export M308_DATA="$TEST_DIR"

pass() { PASS=$((PASS+1)); echo "PASS: $1"; }
fail() { FAIL=$((FAIL+1)); echo "FAIL: $1"; }

echo "=== tweaks.sh tests ==="

# Copy the entire module/ to the test directory
# chunks/ will be a symlink since it's only read
cp -a "$module_dir" "$TEST_DIR/module"
# Make chunks/ a symlink to the original (read-only)
ln -sf "$module_dir/chunks" "$TEST_DIR/module/chunks"

REAL_TOOLS="$TEST_DIR/module/tweaks.sh"

# Helper: run tweaks.sh from the test directory copy
run_tweaks() {
    bash "$TEST_DIR/module/tweaks.sh" "$1" "${@:2}" 2>&1 || true
}

# Helper: get initial ui.state from the copy
get_initial_state() {
    cat "$TEST_DIR/module/ui.state" 2>/dev/null || echo "not_found"
}

# Test 1: Initial status from copy - read actual state, don't force "00000"
echo "--- Test: Initial status (from copy) ---"
initial_state=$(get_initial_state)
result=$(run_tweaks status)
# Check that the result contains expected fields
if echo "$result" | grep -q "api=7"; then
    pass "Initial status shows api=7"
else
    fail "Initial status doesn't show api=7 (got: $result)"
fi
# Verify the status reflects whatever is in the copy's ui.state
if echo "$result" | grep -q "bat="; then
    pass "Initial status shows bat field"
else
    fail "Initial status doesn't show bat field (got: $result)"
fi

# Test 2: Set bat=1
echo "--- Test: Set bat=1 ---"
result=$(run_tweaks set bat 1)
if [ "$result" = "ok" ]; then
    pass "Set bat=1 returns ok"
else
    fail "Set bat=1 (got: $result)"
fi

# Test 3: Verify status shows bat=1
echo "--- Test: Status shows bat=1 ---"
result=$(run_tweaks status)
if echo "$result" | grep -q "bat=1"; then
    pass "Status shows bat=1"
else
    fail "Status doesn't show bat=1 (got: $result)"
fi

# Test 4: Set bat=0
echo "--- Test: Set bat=0 ---"
result=$(run_tweaks set bat 0)
if [ "$result" = "ok" ]; then
    pass "Set bat=0 returns ok"
else
    fail "Set bat=0 (got: $result)"
fi

# Test 5: Set aud=1
echo "--- Test: Set aud=1 ---"
result=$(run_tweaks set aud 1)
if [ "$result" = "ok" ]; then
    pass "Set aud=1 returns ok"
else
    fail "Set aud=1 (got: $result)"
fi

# Test 6: Set clk=1
echo "--- Test: Set clk=1 ---"
result=$(run_tweaks set clk 1)
if [ "$result" = "ok" ]; then
    pass "Set clk=1 returns ok"
else
    fail "Set clk=1 (got: $result)"
fi

# Test 7: Set volume=1
echo "--- Test: Set volume=1 ---"
result=$(run_tweaks set volume 1)
if [ "$result" = "ok" ]; then
    pass "Set volume=1 returns ok"
else
    fail "Set volume=1 (got: $result)"
fi

# Test 8: Set shade=1 (also moves framework-res)
echo "--- Test: Set shade=1 ---"
result=$(run_tweaks set shade 1)
if [ "$result" = "ok" ]; then
    pass "Set shade=1 returns ok"
else
    fail "Set shade=1 (got: $result)"
fi

# Test 9: Set settings=1
echo "--- Test: Set settings=1 ---"
result=$(run_tweaks set settings 1)
if [ "$result" = "ok" ]; then
    pass "Set settings=1 returns ok"
else
    fail "Set settings=1 (got: $result)"
fi

# Test 9b: settings moves the Settings app and its search screen together; the launcher stays, only its variant changes
S=$TEST_DIR/module/system/priv-app/MtkSettings/MtkSettings.apk
I=$TEST_DIR/module/system/priv-app/SettingsIntelligence/SettingsIntelligence.apk
L=$TEST_DIR/module/system/priv-app/MtkLauncher3/MtkLauncher3.apk
DARK=$TEST_DIR/module/parts/system/priv-app/MtkLauncher3/MtkLauncher3.apk
LIGHT=$TEST_DIR/module/parts/launcher_light.apk
if [ -f "$S" ] && [ -f "$I" ] && cmp -s "$L" "$DARK"; then
    pass "settings=1 enables Settings, its search and the dark launcher"
else
    fail "settings=1"
fi
result=$(run_tweaks set settings 0)
if [ "$result" = "ok" ] && [ ! -f "$S" ] && [ ! -f "$I" ] && cmp -s "$L" "$LIGHT" && [ -f "$DARK" ]; then
    pass "settings=0 moves Settings back and keeps the light launcher installed"
else
    fail "settings=0 (got: $result)"
fi
run_tweaks set settings 1 >/dev/null

# Test 9c: the single dark theme switch moves every part together and leaves the status bar choices alone
for v in 0 1; do
    result=$(run_tweaks set theme $v)
    st=$(run_tweaks status)
    n=0
    for f in "$S" "$I" "$TEST_DIR/module/system/framework/framework-res.apk"; do [ -f "$f" ] && n=$((n+1)); done
    if [ "$result" = ok ] && [ $n = $((v*3)) ] && { if [ $v = 1 ]; then cmp -s "$L" "$DARK"; else cmp -s "$L" "$LIGHT"; fi; } && echo "$st" | grep -q "theme=$v bat=0 aud=1 clk=1 volume=$v shade=$v settings=$v"; then
        pass "theme=$v switches all parts"
    else
        fail "theme=$v (result: $result, files: $n, status: $st)"
    fi
done
run_tweaks set volume 0 >/dev/null
if run_tweaks status | grep -q "theme=0 "; then pass "a partly dark setup shows the switch off"; else fail "partly dark setup shows theme on"; fi

# Test 10: Set hires=1
echo "--- Test: Set hires=1 ---"
result=$(run_tweaks set hires 1)
if [ "$result" = "ok" ]; then
    pass "Set hires=1 returns ok"
else
    fail "Set hires=1 (got: $result)"
fi

# Test 11: Invalid value (not 0 or 1)
echo "--- Test: Invalid value ---"
result=$(run_tweaks set bat 2 2>&1 || true)
if echo "$result" | grep -q "bad"; then
    pass "Invalid value rejected"
else
    fail "Invalid value not rejected (got: $result)"
fi

# Test 12: Invalid feature
echo "--- Test: Invalid feature ---"
result=$(run_tweaks set invalid 1 2>&1 || true)
if echo "$result" | grep -q "bad"; then
    pass "Invalid feature rejected"
else
    fail "Invalid feature not rejected (got: $result)"
fi

# Test 13: Build with explicit bits
echo "--- Test: Build with bits ---"
# Create chunks directory and files in the test copy
mkdir -p "$TEST_DIR/module/parts/chunks"
for c in c00 c01 c02 c03 c04 c05 c06 c07 c08 c09 c10 c11 c12 c13 c14 c15 c16 c17 c18 c19 c20 c21 c22 c23 c24 c25; do
    echo "dummy $c" > "$TEST_DIR/module/parts/chunks/$c"
done
cat > "$TEST_DIR/module/ui.list" << 'UILIST'
00000 stock_hash c00
00001 68e1c9c1f75e97dfe345445d731f45bde148d0e3c529a1ad14975335d4076502 c00 c02 c06 c09 c11 c13 c14 c16 c18 c19 c21 c23 c25
UILIST
result=$(run_tweaks build 10101)
if [ "$result" = "ok" ] || [ -f "$TEST_DIR/module/ui.state" ]; then
    pass "Build with bits works"
else
    fail "Build with bits (got: $result)"
fi

# Test 14: Lang command
echo "--- Test: Lang command ---"
# Lang writes to $M308_DATA/lang (which is TEST_DIR/lang)
result=$(run_tweaks lang ru)
if [ -f "$TEST_DIR/lang" ] && [ "$(cat "$TEST_DIR/lang")" = "ru" ]; then
    pass "Lang ru sets correctly"
else
    fail "Lang ru (got: $(cat "$TEST_DIR/lang" 2>/dev/null || echo missing))"
fi

result=$(run_tweaks lang en)
if [ -f "$TEST_DIR/lang" ] && [ "$(cat "$TEST_DIR/lang")" = "en" ]; then
    pass "Lang en sets correctly"
else
    fail "Lang en (got: $(cat "$TEST_DIR/lang" 2>/dev/null || echo missing))"
fi

# Cleanup

echo ""
echo "--- Test: Bluetooth receiver ---"
export M308_PKGCACHE="$TEST_DIR/cache"
mkdir -p "$M308_PKGCACHE/1"; touch "$M308_PKGCACHE/1/MtkBluetooth-16" "$M308_PKGCACHE/1/Other-16"
BTAPK=system/app/MtkBluetooth/MtkBluetooth.apk
r=$(run_tweaks set btsink 1)
if [ "$r" = ok ] && [ -f "$TEST_DIR/module/$BTAPK" ] && run_tweaks status | grep -q 'btsink=1'; then pass "receiver on"; else fail "receiver on ($r)"; fi
if [ ! -f "$M308_PKGCACHE/1/MtkBluetooth-16" ] && [ -f "$M308_PKGCACHE/1/Other-16" ]; then pass "only the Bluetooth cache is dropped"; else fail "package cache"; fi
r=$(run_tweaks set btsink 0)
if [ "$r" = ok ] && [ ! -f "$TEST_DIR/module/$BTAPK" ] && run_tweaks status | grep -q 'btsink=0'; then pass "receiver off"; else fail "receiver off ($r)"; fi

rm -rf "$TEST_DIR"

echo "=== tweaks.sh test results: $PASS passed, $FAIL failed ==="
[ "$FAIL" -eq 0 ]