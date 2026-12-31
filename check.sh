#!/usr/bin/env bash
# check.sh - Comprehensive pre-deploy validation
set -euo pipefail

PROJECT_DIR="$(cd "$(dirname "$0")" && pwd)"
MODULE_DIR="$PROJECT_DIR/module"
ERRORS=0

echo "=== check.sh: Syntax check on module shell scripts ==="

# sh -n syntax check on all .sh files in module/
echo "Checking shell script syntax..."
for shfile in "$MODULE_DIR"/charge.sh "$MODULE_DIR"/power.sh "$MODULE_DIR"/tweaks.sh "$MODULE_DIR"/keys.sh "$MODULE_DIR"/customize.sh "$MODULE_DIR"/service.sh "$MODULE_DIR"/modem.sh "$MODULE_DIR"/uninstall.sh "$MODULE_DIR"/volume.sh "$MODULE_DIR"/widget.sh "$MODULE_DIR"/battery.sh "$MODULE_DIR"/headphones.sh "$MODULE_DIR"/services.sh "$MODULE_DIR"/screen.sh "$MODULE_DIR"/dac.sh "$MODULE_DIR"/hal.sh "$MODULE_DIR"/mute.sh; do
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

# the player runs these with mksh, which reads some patterns differently from bash
if command -v mksh >/dev/null 2>&1; then
    for shfile in "$MODULE_DIR"/*.sh "$PROJECT_DIR"/tools/*.sh; do
        head -n 1 "$shfile" | grep -q bash && continue
        mksh -n "$shfile" || { echo "  FAIL: mksh $(basename "$shfile")"; ERRORS=$((ERRORS + 1)); }
    done
else
    echo "  WARNING: mksh not installed, Android shell syntax not checked"
fi

# Check for invalid quoted script execution with arguments inside quotes: sh "[^"]*\.sh [a-z]
echo "Checking for quoted script arguments in module/*.sh..."
for shfile in "$MODULE_DIR"/*.sh; do
    if [ -f "$shfile" ]; then
        if grep -qE 'sh "[^"]*\.sh [a-z]' "$shfile"; then
            echo "  FAIL: $(basename "$shfile") contains quoted script path with argument inside quotes"
            ERRORS=$((ERRORS + 1))
        fi
    fi
done
echo ""

# --- JavaScript check from index.html (node if installed, else warning) ---
echo "Checking Webroot JavaScript..."
INDEX_HTML="$MODULE_DIR/webroot/index.html"
if [ -f "$INDEX_HTML" ]; then
    if command -v node >/dev/null 2>&1; then
        # Extract JavaScript from <script> tags and check syntax
        JS_TMP=$(mktemp --suffix=.js)
        sed -n '/<script>/,/<\/script>/p' "$INDEX_HTML" | sed 's/.*<script>//;s/<\/script>.*//' > "$JS_TMP"
        if [ -s "$JS_TMP" ]; then
            if node -c "$JS_TMP" 2>/dev/null; then
                echo "  OK: index.html JavaScript syntax valid"
            else
                echo "  FAIL: index.html JavaScript syntax error"
                node -c "$JS_TMP" || true
                ERRORS=$((ERRORS + 1))
            fi
        else
            echo "  WARNING: No JavaScript found in index.html"
        fi
        rm -f "$JS_TMP"
    else
        echo "  WARNING: node not installed, skipping JS syntax check"
    fi
else
    echo "  MISSING: $INDEX_HTML"
    ERRORS=$((ERRORS + 1))
fi
echo ""

# --- Verify XML manifest and resources ---
echo "Verifying Android resources..."
MANIFEST="$PROJECT_DIR/m308-tweaks/AndroidManifest.xml"
if [ -f "$MANIFEST" ]; then
    if grep -q "package=" "$MANIFEST"; then
        echo "  OK: AndroidManifest.xml exists and looks valid"
    else
        echo "  FAIL: AndroidManifest.xml invalid"
        ERRORS=$((ERRORS + 1))
    fi
else
    echo "  MISSING: $MANIFEST"
    ERRORS=$((ERRORS + 1))
fi

APKTOOL_YML="$PROJECT_DIR/m308-tweaks/apktool.yml"
if [ -f "$APKTOOL_YML" ]; then
    echo "  OK: apktool.yml exists"
else
    echo "  MISSING: $APKTOOL_YML"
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