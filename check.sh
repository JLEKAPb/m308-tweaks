#!/usr/bin/env bash
# check.sh - Comprehensive pre-deploy validation
set -euo pipefail

PROJECT_DIR="$(cd "$(dirname "$0")" && pwd)"
MODULE_DIR="$PROJECT_DIR/module"
ERRORS=0

echo "=== check.sh: Syntax check on module shell scripts ==="

# sh -n syntax check on all .sh files in module/
echo "Checking shell script syntax..."
for shfile in "$MODULE_DIR"/charge.sh "$MODULE_DIR"/power.sh "$MODULE_DIR"/tweaks.sh "$MODULE_DIR"/keys.sh "$MODULE_DIR"/customize.sh "$MODULE_DIR"/service.sh; do
    if [ -f "$shfile" ]; then
        if bash -n "$shfile" 2>&1; then
            echo "  OK: $(basename "$shfile")"
        else
            echo "  FAIL: $(basename "$shfile")"
            ERRORS=$((ERRORS + 1))
        fi
    else
        echo "  MISSING: $(basename "$shfile")"
        ERRORS=$((ERRORS + 1))
    fi
done
echo ""

# --- JavaScript check from index.html (node if installed, else warning) ---
echo "Checking Webroot JavaScript..."
INDEX_HTML="$MODULE_DIR/webroot/index.html"
if [ -f "$INDEX_HTML" ]; then
    if command -v node >/dev/null 2>&1; then
        # Simple JS syntax check - just verify the file can be parsed
        # We check for obvious syntax issues by running node with -c if available
        if node -c "$INDEX_HTML" 2>/dev/null; then
            echo "  OK: index.html JavaScript syntax valid"
        else
            echo "  WARNING: index.html JavaScript syntax check failed (node -c)"
            ERRORS=$((ERRORS + 1))
        fi
    else
        echo "  WARNING: node not installed, skipping JS syntax check"
        echo "  (install node.js for JavaScript validation)"
    fi
else
    echo "  MISSING: $INDEX_HTML"
    ERRORS=$((ERRORS + 1))
fi
echo ""

# --- Verify XML manifest and resources ---
echo "Verifying Android resources..."
ANDROIDMANIFEST="$MODULE_DIR/AndroidManifest.xml"
if [ -f "$ANDROIDMANIFEST" ]; then
    # Basic checks: file exists and has content
    if grep -q "package=" "$ANDROIDMANIFEST" && grep -q "android:versionCode" "$ANDROIDMANIFEST"; then
        echo "  OK: AndroidManifest.xml has required elements"
    else
        echo "  WARNING: AndroidManifest.xml missing some expected elements"
        ERRORS=$((ERRORS + 1))
    fi
else
    echo "  WARNING: AndroidManifest.xml not found in module/"
    ERRORS=$((ERRORS + 1))
fi

# Check for resources directory
if [ -d "$MODULE_DIR/res" ]; then
    echo "  OK: res/ directory exists"
else
    echo "  WARNING: res/ directory not found in module/"
    ERRORS=$((ERRORS + 1))
fi
echo ""

# --- Run tests/ ---
TESTS_DIR="$PROJECT_DIR/tests"
if [ -d "$TESTS_DIR" ]; then
    echo "Running tests..."
    if [ -x "$TESTS_DIR/run_tests.sh" ]; then
        bash "$TESTS_DIR/run_tests.sh"
    else
        # Try running any test files found
        for testfile in "$TESTS_DIR"/test_*.sh; do
            if [ -f "$testfile" ]; then
                echo "  Running: $(basename "$testfile")"
                bash "$testfile" 2>&1 || ERRORS=$((ERRORS + 1))
            fi
        done
    fi
else
    echo "No tests/ directory found - skipping test suite (create tests/ to run tests)"
fi
echo ""

# --- Summary ---
echo "=== check.sh Summary ==="
if [ $ERRORS -eq 0 ]; then
    echo "All checks passed!"
    exit 0
else
    echo "$ERRORS check(s) failed."
    exit 1
fi