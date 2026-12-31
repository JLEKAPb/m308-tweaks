#!/usr/bin/env bash
# test_service.sh - Tests for service.sh script execution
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

echo "=== service.sh tests ==="

# Copy service.sh to test directory
cp "$module_dir/service.sh" "$TEST_DIR/service.sh"

# Create stubs for keys.sh, power.sh, charge.sh
for script in keys.sh power.sh charge.sh modem.sh volume.sh headphones.sh screen.sh dac.sh mute.sh; do
    cat <<'EOF' > "$TEST_DIR/$script"
#!/bin/sh
name=$(basename "$0")
echo "$name $1" >> "$(dirname "$0")/log.txt"
EOF
    chmod +x "$TEST_DIR/$script"
done

# Run service.sh
sh "$TEST_DIR/service.sh" 2>/dev/null || true

# Check log output
if [ -f "$TEST_DIR/log.txt" ]; then
    log_content=$(cat "$TEST_DIR/log.txt")
    expected=$(cat <<'EOF'
keys.sh start
power.sh start
charge.sh start
modem.sh start
volume.sh start
headphones.sh start
screen.sh start
dac.sh start
mute.sh start
EOF
)
    if [ "$log_content" = "$expected" ]; then
        pass "service.sh executes keys.sh, power.sh, charge.sh, modem.sh, volume.sh, headphones.sh, screen.sh, dac.sh, mute.sh with 'start' argument"
    else
        fail "service.sh log mismatch. Expected:\n$expected\nGot:\n$log_content"
    fi
else
    fail "service.sh did not execute any scripts (log.txt not created)"
fi

echo ""
echo "=== service.sh test results: $PASS passed, $FAIL failed ==="
[ "$FAIL" -eq 0 ]
