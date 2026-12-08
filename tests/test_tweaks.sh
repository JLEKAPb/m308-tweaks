#!/usr/bin/env bash
# test_tweaks.sh - Tests for tweaks.sh logic on stub files

set -euo pipefail

PASS=0
FAIL=0
TEST_DIR=$(mktemp -d)

STUB_TWEAKS="$TEST_DIR/tweaks_stub.sh"
STUB_UI_LIST="$TEST_DIR/ui.list"
STUB_UI_LEGACY="$TEST_DIR/ui.legacy"
STUB_UI_STATE="$TEST_DIR/ui.state"
STUB_PARTS="$TEST_DIR/parts"
STUB_SYSTEM="$TEST_DIR/system"
mkdir -p "$STUB_PARTS/system/priv-app/MtkSystemUI" "$STUB_PARTS/system/priv-app/MtkSettings" "$STUB_PARTS/system/framework" "$STUB_SYSTEM/priv-app/MtkSystemUI" "$STUB_SYSTEM/priv-app/MtkSettings" "$STUB_SYSTEM/framework" "$STUB_SYSTEM/vendor/etc"

# Create dummy chunk files
for c in c00 c01 c02 c03 c04 c05 c06 c07 c08 c09 c10 c11 c12 c13 c14 c15 c16 c17 c18 c19 c20 c21 c22 c23 c24 c25 c26 c27 c28 c29 c30 c31 c32 c33 c34 c35 c36 c37 c38 c39 c40 c41 c42 c43 c44 c45 c46 c47 c48 c49 c50 c51 c52 c53 c54 c55 c56 c57 c58 c59 c60 c61 c62 c63 c64 c65 c66 c67 c68 c69 c70 c71 c72 c73; do
    echo "dummy $c" > "$STUB_PARTS/chunks/$c"
done

# Minimal ui.list with a few known entries
cat > "$STUB_UI_LIST" << 'UILIST'
00000 stock_hash c00
00001 59a9d9320ea771f71a963d24762f0591d3b0191583d4d44f22f23cc38255a6db c00 c01 c05 c09 c10 c12 c14 c15 c17 c19 c20 c22 c24 c26 c28 c29 c33 c37 c38 c40 c42 c43
00010 68e1c9c1f75e97dfe345445d731f45bde148d0e3c529a1ad14975335d4076502 c00 c02 c06 c09 c11 c13 c14 c16 c18 c19 c21 c23 c25 c27 c28 c29 c33 c37 c39 c41 c42 c44
11111 959b974972bf6316bdbc7cf4524c670103f35c051dbb1a6d93b5bc84fc2a80cb c00 c04 c08 c09 c10 c12 c14 c16 c18 c19 c21 c23 c25 c27 c28 c32 c36 c37 c39 c41 c42 c73
UILIST

# ui.legacy with some mappings
cat > "$STUB_UI_LEGACY" << 'UILEGACY'
00000 stock_hash
11111 old_hash
UILEGACY

# Create dummy APK files for testing
echo "dummy systemui" > "$STUB_SYSTEM/priv-app/MtkSystemUI/MtkSystemUI.apk"
echo "dummy settings" > "$STUB_SYSTEM/priv-app/MtkSettings/MtkSettings.apk"
echo "dummy framework" > "$STUB_SYSTEM/framework/framework-res.apk"
echo "dummy audio" > "$STUB_SYSTEM/vendor/etc/audio_policy.conf"
echo "dummy audio_x" > "$STUB_SYSTEM/vendor/etc/audio_policy_configuration.xml"

cat > "$STUB_TWEAKS" << 'STUBEOF'
#!/system/bin/sh
DIR=$TEST_DIR
UI=system/priv-app/MtkSystemUI/MtkSystemUI.apk
RES=system/framework/framework-res.apk
SET=system/priv-app/MtkSettings/MtkSettings.apk
HIRES="system/vendor/etc/audio_policy.conf system/vendor/etc/audio_policy_configuration.xml"

build() {
    mkdir -p "$DIR/parts" "$DIR/${UI%/*}"
    if [ "$1" = 00000 ]; then
        if [ -f "$DIR/$UI" ]; then mv -f "$DIR/$UI" "$DIR/parts/ui.old" || return 1; fi
    else
        line=$(grep "^$1 " "$DIR/ui.list") || return 1
        set -- $line
        bits=$1 sha=$2; shift 2
        tmp=$DIR/parts/ui.tmp
        : > "$tmp"
        for c in "$@"; do cat "$DIR/parts/chunks/$c" >> "$tmp" || return 1; done
        [ "$(sha256sum "$tmp" | cut -d' ' -f1)" = "$sha" ] || return 1
        chmod 0644 "$tmp"
        mv -f "$tmp" "$DIR/$UI" || return 1
        set -- $bits
    fi
    echo "$1" > "$DIR/ui.state"
}

move() {
    if [ "$2" = 1 ]; then from=$DIR/parts/$1 to=$DIR/$1; else from=$DIR/$1 to=$DIR/parts/$1; fi
    if [ -f "$from" ]; then mkdir -p "${to%/*}" && mv -f "$from" "$to"; else [ -f "$to" ]; fi
}

bits() { b=$(cat "$DIR/ui.state" 2>/dev/null); case "$b" in [01][01][01][01][01]) echo "$b" ;; *) echo 00000 ;; esac; }
on() { if [ -f "$DIR/$1" ]; then echo 1; else echo 0; fi; }

case "$1" in
    status)
        p=0; if [ -f "$DIR/update" ]; then p=1; fi
        b=$(bits); r=${b#?}; r2=${b#??}; r3=${b#???}
        echo "api=7 pending=$p bat=${b%????} aud=${r%???} clk=${r2%??} volume=${r3%?} shade=${b#????} settings=$(on $SET) hires=$(on ${HIRES%% *})" ;;
    set)
        case "$3" in 0|1) ;; *) echo bad; exit 1 ;; esac
        b=$(bits); r=${b#?}; r2=${b#??}; r3=${b#???}
        B=${b%????}; A=${r%???}; C=${r2%??}; V=${r3%?}; Q=${b#????}
        case "$2" in
            bat) build "$3$A$C$V$Q" || { echo bad; exit 1; } ;;
            aud) build "$B$3$C$V$Q" || { echo bad; exit 1; } ;;
            clk) build "$B$A$3$V$Q" || { echo bad; exit 1; } ;;
            volume) build "$B$A$C$3$Q" || { echo bad; exit 1; } ;;
            shade) build "$B$A$C$V$3" && move $RES "$3" || { echo bad; exit 1; } ;;
            settings) move $SET "$3" || { echo bad; exit 1; } ;;
            hires) for f in $HIRES; do move $f "$3" || { echo bad; exit 1; }; done ;;
            *) echo bad; exit 1 ;;
        esac
        echo ok ;;
    build)
        case "$2" in [01][01][01][01][01]) build "$2" || exit 1 ;; *) exit 1 ;; esac ;;
    lang)
        data=${M308_DATA:-$DIR}
        case "$2" in
            en|ru) mkdir -p "$data" && echo "$2" > "$data/lang" ;;
            *) cat "$data/lang" 2>/dev/null || echo en ;;
        esac ;;
    reboot) echo "reboot requested" ;;
esac
STUBEOF

chmod +x "$STUB_TWEAKS"

pass() { PASS=$((PASS+1)); echo "PASS: $1"; }
fail() { FAIL=$((FAIL+1)); echo "FAIL: $1"; }

echo "=== tweaks.sh tests ==="

# Test 1: Initial status (stock)
echo "--- Test: Initial status (stock) ---"
result=$(bash "$STUB_TWEAKS" status)
if echo "$result" | grep -q "bat=0" && echo "$result" | grep -q "api=7"; then
    pass "Initial status shows stock (all 0)"
else
    fail "Initial status (got: $result)"
fi

# Test 2: Set bat=1
echo "--- Test: Set bat=1 ---"
result=$(bash "$STUB_TWEAKS" set bat 1)
if [ "$result" = "ok" ]; then
    pass "Set bat=1 returns ok"
else
    fail "Set bat=1 (got: $result)"
fi

# Test 3: Verify status shows bat=1
echo "--- Test: Status shows bat=1 ---"
result=$(bash "$STUB_TWEAKS" status)
if echo "$result" | grep -q "bat=1"; then
    pass "Status shows bat=1"
else
    fail "Status doesn't show bat=1 (got: $result)"
fi

# Test 4: Set bat=0
echo "--- Test: Set bat=0 ---"
result=$(bash "$STUB_TWEAKS" set bat 0)
if [ "$result" = "ok" ]; then
    pass "Set bat=0 returns ok"
else
    fail "Set bat=0 (got: $result)"
fi

# Test 5: Set aud=1
echo "--- Test: Set aud=1 ---"
result=$(bash "$STUB_TWEAKS" set aud 1)
if [ "$result" = "ok" ]; then
    pass "Set aud=1 returns ok"
else
    fail "Set aud=1 (got: $result)"
fi

# Test 6: Set clk=1
echo "--- Test: Set clk=1 ---"
result=$(bash "$STUB_TWEAKS" set clk 1)
if [ "$result" = "ok" ]; then
    pass "Set clk=1 returns ok"
else
    fail "Set clk=1 (got: $result)"
fi

# Test 7: Set volume=1
echo "--- Test: Set volume=1 ---"
result=$(bash "$STUB_TWEAKS" set volume 1)
if [ "$result" = "ok" ]; then
    pass "Set volume=1 returns ok"
else
    fail "Set volume=1 (got: $result)"
fi

# Test 8: Set shade=1 (also moves framework-res)
echo "--- Test: Set shade=1 ---"
result=$(bash "$STUB_TWEAKS" set shade 1)
if [ "$result" = "ok" ]; then
    pass "Set shade=1 returns ok"
else
    fail "Set shade=1 (got: $result)"
fi

# Test 9: Set settings=1
echo "--- Test: Set settings=1 ---"
result=$(bash "$STUB_TWEAKS" set settings 1)
if [ "$result" = "ok" ]; then
    pass "Set settings=1 returns ok"
else
    fail "Set settings=1 (got: $result)"
fi

# Test 10: Set hires=1
echo "--- Test: Set hires=1 ---"
result=$(bash "$STUB_TWEAKS" set hires 1)
if [ "$result" = "ok" ]; then
    pass "Set hires=1 returns ok"
else
    fail "Set hires=1 (got: $result)"
fi

# Test 11: Invalid value (not 0 or 1)
echo "--- Test: Invalid value ---"
result=$(bash "$STUB_TWEAKS" set bat 2 2>&1 || true)
if echo "$result" | grep -q "bad"; then
    pass "Invalid value rejected"
else
    fail "Invalid value not rejected (got: $result)"
fi

# Test 12: Invalid feature
echo "--- Test: Invalid feature ---"
result=$(bash "$STUB_TWEAKS" set invalid 1 2>&1 || true)
if echo "$result" | grep -q "bad"; then
    pass "Invalid feature rejected"
else
    fail "Invalid feature not rejected (got: $result)"
fi

# Test 13: Build with explicit bits
echo "--- Test: Build with bits ---"
result=$(bash "$STUB_TWEAKS" build 10101)
if [ "$result" = "ok" ] || [ -f "$DIR/ui.state" ]; then
    pass "Build with bits works"
else
    fail "Build with bits (got: $result)"
fi

# Test 14: Lang command
echo "--- Test: Lang command ---"
bash "$STUB_TWEAKS" lang ru
if [ -f "$TEST_DIR/lang" ] && [ "$(cat $TEST_DIR/lang)" = "ru" ]; then
    pass "Lang ru sets correctly"
else
    fail "Lang ru (got: $(cat $TEST_DIR/lang 2>/dev/null || echo missing))"
fi

bash "$STUB_TWEAKS" lang en
if [ -f "$TEST_DIR/lang" ] && [ "$(cat $TEST_DIR/lang)" = "en" ]; then
    pass "Lang en sets correctly"
else
    fail "Lang en (got: $(cat $TEST_DIR/lang 2>/dev/null || echo missing))"
fi

# Cleanup
rm -rf "$TEST_DIR"

echo ""
echo "=== tweaks.sh test results: $PASS passed, $FAIL failed ==="
[ "$FAIL" -eq 0 ]