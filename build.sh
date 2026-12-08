#!/usr/bin/env bash
# Builds and signs out/tweaks.apk from the m308-tweaks project (apktool + JDK only).
set -euo pipefail
cd "$(dirname "$0")"
command -v apktool >/dev/null || { echo "apktool not found"; exit 1; }
command -v keytool >/dev/null && command -v jarsigner >/dev/null || { echo "JDK not found (keytool, jarsigner)"; exit 1; }
[ -f m308-tweaks/assets/m308-tweaks.zip ] || { echo "module zip missing: m308-tweaks/assets/m308-tweaks.zip"; exit 1; }
VER=$(apktool --version | head -n1 | tr -d '\r')
sed -i "s/^version: .*/version: $VER/" m308-tweaks/apktool.yml
# KEEP tweaks.keystore: an APK signed with another key cannot be updated in place
[ -f tweaks.keystore ] || keytool -genkeypair -keystore tweaks.keystore -storepass m308tweaks -keypass m308tweaks \
    -alias m308 -keyalg RSA -keysize 2048 -validity 10000 -dname "CN=Tweaks"
rm -rf out && mkdir out
apktool b m308-tweaks -o out/tweaks.apk
jarsigner -keystore tweaks.keystore -storepass m308tweaks -keypass m308tweaks \
    -sigalg SHA256withRSA -digestalg SHA-256 out/tweaks.apk m308
jarsigner -verify out/tweaks.apk | head -n 1
echo "Done: $(pwd)/out/tweaks.apk"
