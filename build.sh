#!/usr/bin/env bash
# Builds and signs out/tweaks.apk from the m308-tweaks project (apktool + JDK only).
set -euo pipefail
cd "$(dirname "$0")"
command -v apktool >/dev/null || { echo "apktool not found"; exit 1; }
command -v keytool >/dev/null && command -v jarsigner >/dev/null || { echo "JDK not found (keytool, jarsigner)"; exit 1; }
[ -f m308-tweaks/assets/m308-tweaks.zip ] || { echo "module zip missing: m308-tweaks/assets/m308-tweaks.zip"; exit 1; }
VER=$(apktool --version | head -n1 | tr -d '\r')
sed -i "s/^version: .*/version: $VER/" m308-tweaks/apktool.yml
# the keystore password comes from the KS_PASS environment variable, from the file
# ~/.config/m308-tweaks/keystore-pass (outside the repo, readable only by you), or is asked for
PASS_FILE=${M308_KS_PASS_FILE:-$HOME/.config/m308-tweaks/keystore-pass}
if [ -z "${KS_PASS:-}" ] && [ -f "$PASS_FILE" ]; then
    KS_PASS=$(head -n1 "$PASS_FILE")
    export KS_PASS
fi
if [ -z "${KS_PASS:-}" ]; then
    read -rsp "Keystore password: " KS_PASS < /dev/tty; echo
    export KS_PASS
fi
# KEEP tweaks.keystore: an APK signed with another key cannot be updated in place
[ -f tweaks.keystore ] || keytool -genkeypair -keystore tweaks.keystore -storepass:env KS_PASS -keypass:env KS_PASS \
    -alias m308 -keyalg RSA -keysize 2048 -validity 10000 -dname "CN=Tweaks"
rm -rf out && mkdir out
apktool b m308-tweaks -o out/tweaks.apk
jarsigner -keystore tweaks.keystore -storepass:env KS_PASS -keypass:env KS_PASS \
    -sigalg SHA256withRSA -digestalg SHA-256 out/tweaks.apk m308
jarsigner -verify out/tweaks.apk | head -n 1
echo "Done: $(pwd)/out/tweaks.apk"
