#!/usr/bin/env bash
# run_tests.sh - Test runner for all module tests
set -euo pipefail

TESTS_DIR="$(cd "$(dirname "$0")" && pwd)"
TOTAL_PASS=0
TOTAL_FAIL=0

run_test() {
    local test_name="$1"
    local test_script="$2"
    echo "=== $test_name ==="
    if bash "$test_script"; then
        echo "✓ $test_name PASSED"
        return 0
    else
        echo "✗ $test_name FAILED"
        return 1
    fi
}

echo "Starting test suite..."
echo ""

# Run all test_*.sh scripts
for test_script in "$TESTS_DIR"/test_*.sh; do
    if [ -f "$test_script" ]; then
        test_name=$(basename "$test_script" .sh)
        if run_test "$test_name" "$test_script"; then
            TOTAL_PASS=$((TOTAL_PASS + 1))
        else
            TOTAL_FAIL=$((TOTAL_FAIL + 1))
        fi
    fi
done

echo ""
echo "=== Test Suite Summary ==="
echo "Test suites passed: $TOTAL_PASS"
echo "Test suites failed: $TOTAL_FAIL"

[ "$TOTAL_FAIL" -eq 0 ]