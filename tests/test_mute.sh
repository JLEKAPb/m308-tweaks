#!/usr/bin/env bash
# test_mute.sh - mute.sh with a fake logcat and a fake "media"
module_dir="$(cd "$(dirname "${BASH_SOURCE[0]}")/../module" && pwd)"
set -uo pipefail
T=$(mktemp -d)
trap 'rm -rf "$T"' EXIT
echo "=== mute.sh tests ==="
mkdir "$T/bin"
cat > "$T/bin/logcat" <<E
#!/bin/sh
cat "$T/lines"
exec sleep 30
E
cat > "$T/bin/media" <<E
#!/bin/sh
case "\$4" in --get) echo "[v] volume is \$(cat "$T/index") in range [0..100]" ;; --set) echo "\$5" >> "$T/sets" ;; esac
E
chmod +x "$T/bin/"*
SH=$(command -v mksh || command -v sh)
FAIL=0
run() { # INDEX LINES: prints the indexes that were set
    echo "$1" > "$T/index"; : > "$T/sets"; printf "$2" > "$T/lines"
    PATH="$T/bin:$PATH" M308_DATA="$T/data" timeout 2 "$SH" "$module_dir/mute.sh" watch >/dev/null 2>&1
    tr '\n' ' ' < "$T/sets"
}
mkdir "$T/data"
check() { if [ "$2" = "$3" ]; then echo "PASS: $1"; else echo "FAIL: $1 (got '$2', want '$3')"; FAIL=1; fi; }
Z='D/x: setMasterVolume(), volume = 0.000000\n'
check "zero with volume 12: down and back" "$(run 12 "$Z")" "11 12 "
check "volume 1: up and back" "$(run 1 "$Z")" "2 1 "
check "muted by the user: left alone" "$(run 0 "$Z")" ""
check "real volume written: left alone" "$(run 12 'D/x: setMasterVolume(), volume = 0.120000\n')" ""
check "at most 5 in a row" "$(run 12 "$Z$Z$Z$Z$Z$Z$Z$Z" | wc -w | tr -d ' ')" "10"
exit $FAIL
