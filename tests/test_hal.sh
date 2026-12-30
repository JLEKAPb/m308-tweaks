#!/usr/bin/env bash
# test_hal.sh - hal.sh leaves a library it does not know alone (the real one is the maker's, not in the repo)
module_dir="$(cd "$(dirname "${BASH_SOURCE[0]}")/../module" && pwd)"
set -euo pipefail
T=$(mktemp -d)
trap 'rm -rf "$T"' EXIT
echo "=== hal.sh tests ==="
mkdir -p "$T/root/system/vendor/lib/hw" "$T/mod"
echo other > "$T/root/system/vendor/lib/hw/audio.primary.mt6750.so"
M308_SYSROOT="$T/root" sh "$module_dir/hal.sh" "$T/mod" > "$T/out"
if [ -z "$(find "$T/mod" -type f)" ] && grep -q unknown "$T/out"; then echo "PASS: unknown library left alone"
else echo "FAIL: unknown library"; exit 1; fi
