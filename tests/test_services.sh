#!/usr/bin/env bash
# test_services.sh - services.sh against a fake package manager
module_dir="$(cd "$(dirname "${BASH_SOURCE[0]}")/../module" && pwd)"

PASS=0
FAIL=0
T=$(mktemp -d)
trap 'rm -rf "$T"' EXIT
pass() { PASS=$((PASS+1)); echo "PASS: $1"; }
fail() { FAIL=$((FAIL+1)); echo "FAIL: $1"; }
check() { if [ "$2" = "$3" ]; then pass "$1"; else fail "$1 (got '$2', want '$3')"; fi; }

echo "=== services.sh tests ==="
mkdir -p "$T/bin" "$T/pkg" "$T/data" "$T/svcd"
# one file per app, holding its state: on | off | removed
cat > "$T/bin/pm" <<X
#!/bin/sh
case "\$1" in
    list)
        for f in "$T"/pkg/*; do
            s=\$(cat "\$f")
            case "\$3" in -e) [ \$s = on ] ;; -u) true ;; *) [ \$s != removed ] ;; esac && echo "package:\${f##*/}"
        done ;;
    disable-user) echo off > "$T/pkg/\$4" ;;
    enable) [ "\$(cat "$T/pkg/\$2")" != removed ] && echo on > "$T/pkg/\$2" ;;
esac
X
printf '#!/bin/sh\necho off > "%s/pkg/$3"\n' "$T" > "$T/bin/cmd"
chmod +x "$T/bin"/*
export PATH="$T/bin:$PATH" M308_DATA="$T/data" M308_SVCD="$T/svcd"
svc() { sh "$module_dir/services.sh" "$@"; }
get() { cat "$T/pkg/$1"; }

for p in com.example com.mediatek.ygps com.android.protips com.maxmpz.audioplayer; do echo on > "$T/pkg/$p"; done
echo removed > "$T/pkg/com.android.se"
check "some enabled" "$(svc status)" "0"
check "switch on" "$(svc set 1)" "ok"
check "listed apps disabled" "$(get com.example) $(get com.mediatek.ygps) $(get com.android.protips)" "off off off"
check "other apps untouched" "$(get com.maxmpz.audioplayer)" "on"
check "state on" "$(svc status)" "1"
check "switch off" "$(svc set 0)" "ok"
check "all back, removed ones too" "$(get com.example) $(get com.android.se)" "on on"
check "absent apps are not created" "$(ls "$T/pkg" | wc -l | tr -d ' ')" "5"
check "bad value" "$(svc set 2)" "bad"

shell_list=$(svc list | tr ' ' '\n' | sort)
page_list=$(sed -n '/^var SVC = \[/,/^\];/p' "$module_dir/webroot/index.html" | sed -n 's/^  \["\([^"]*\)".*/\1/p' | sort)
check "page shows the same list" "$page_list" "$shell_list"

svc set 1 >/dev/null
M308_DATA="$T/data" sh "$module_dir/uninstall.sh"
check "uninstall leaves a restore script" "$(sh -n "$T/svcd/m308_services.sh" && grep -c 'com.example.call' "$T/svcd/m308_services.sh")" "1"

echo "=== Results: $PASS passed, $FAIL failed ==="
[ "$FAIL" -eq 0 ]
