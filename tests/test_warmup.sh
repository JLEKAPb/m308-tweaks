#!/usr/bin/env bash
# test_warmup.sh - Tests for warmup.sh logic using real module/warmup.sh
# with environment variables pointing to stub files in temp directory

# Get module directory relative to test script location
module_dir="$(cd "$(dirname "${BASH_SOURCE[0]}")/../module" && pwd)"

set -euo pipefail

PASS=0
FAIL=0
TEST_DIR=$(mktemp -d)

cleanup() {
    rm -rf "$TEST_DIR" 2>/dev/null || true
}
trap cleanup EXIT

pass() { PASS=$((PASS+1)); echo "PASS: $1"; }
fail() { FAIL=$((FAIL+1)); echo "FAIL: $1"; }

echo "=== warmup.sh tests ==="

# Test 1: Default status is "on"
echo "--- Test: Default status ---"
stub_dir="$TEST_DIR/stub1"
mkdir -p "$stub_dir"
export M308_DATA="$stub_dir"
result=$(bash "$module_dir/warmup.sh" status)
if [ "$result" = "on" ]; then
    pass "Default status is on"
else
    fail "Default status should be on (got: $result)"
fi

# Test 2: Set off
echo "--- Test: Set off ---"
result=$(bash "$module_dir/warmup.sh" set off)
if [ "$result" = "ok" ]; then
    pass "Set off returns ok"
else
    fail "Set off returns ok (got: $result)"
fi

# Test 3: Status shows off
echo "--- Test: Status shows off ---"
result=$(bash "$module_dir/warmup.sh" status)
if [ "$result" = "off" ]; then
    pass "Status shows off after disable"
else
    fail "Status shows off (got: $result)"
fi

# Test 4: Set on
echo "--- Test: Set on ---"
result=$(bash "$module_dir/warmup.sh" set on)
if [ "$result" = "ok" ]; then
    pass "Set on returns ok"
else
    fail "Set on returns ok (got: $result)"
fi

# Test 5: Status shows on
echo "--- Test: Status shows on ---"
result=$(bash "$module_dir/warmup.sh" status)
if [ "$result" = "on" ]; then
    pass "Status shows on after enable"
else
    fail "Status shows on (got: $result)"
fi

# Test 6: Invalid value
echo "--- Test: Invalid value ---"
result=$(bash "$module_dir/warmup.sh" set invalid 2>&1 || true)
if echo "$result" | grep -q "bad"; then
    pass "Invalid value rejected"
else
    fail "Invalid value not rejected (got: $result)"
fi

# Test 7: Empty value
echo "--- Test: Empty value ---"
result=$(bash "$module_dir/warmup.sh" set "" 2>&1 || true)
if echo "$result" | grep -q "bad"; then
    pass "Empty value rejected"
else
    fail "Empty value not rejected (got: $result)"
fi

# Test 8: apply command runs but we can't test am broadcast in test env
# Stub getprop to immediately return boot_completed=1
echo "--- Test: Apply command exists ---"
M308_GETPROP="echo 1"
export M308_GETPROP
result=$(bash "$module_dir/warmup.sh" apply 2>&1 || true)
# Just verify it doesn't crash with "bad"
if ! echo "$result" | grep -q "bad"; then
    pass "Apply command runs without 'bad' error"
else
    fail "Apply command failed (got: $result)"
fi

echo ""
echo "=== warmup.sh test results: $PASS passed, $FAIL failed ==="
[ "$FAIL" -eq 0 ]