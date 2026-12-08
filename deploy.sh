#!/usr/bin/env bash
# deploy.sh - Full deploy: check, package, build, and install tweaks
set -euo pipefail

PROJECT_DIR="$(cd "$(dirname "$0")" && pwd)"
MODULE_DIR="$PROJECT_DIR/module"
ASSETS_DIR="$PROJECT_DIR/m308-tweaks/assets"
BUILD_SCRIPT="$PROJECT_DIR/build.sh"
ZIP_SOURCE="$MODULE_DIR/../m308-tweaks/assets/m308-tweaks.zip"  # backup reference

INSTALL=true
if [[ "${1:-}" == "--no-install" ]]; then
    INSTALL=false
fi

# --- check.sh ---
echo "=== Running check.sh ==="
bash "$PROJECT_DIR/check.sh"
echo ""

# --- Pack module/ into m308-tweaks/assets/m308-tweaks.zip ---
echo "=== Packing module into zip ==="
# Remove old zip if exists
rm -f "$ASSETS_DIR/m308-tweaks.zip"

# Create zip from module/ with maximum compression (-9)
# Preserve permissions: store file times and permissions, use -j junk paths but keep inside structure
cd "$MODULE_DIR"
zip -r -9 "$ASSETS_DIR/m308-tweaks.zip" . \
    charge.sh power.sh tweaks.sh keys.sh module.prop \
    ui.list ui.legacy customize.sh service.sh \
    chunks/ webroot/ parts/ system/
cd "$PROJECT_DIR"

echo "Zip created: $ASSETS_DIR/m308-tweaks.zip"
ls -la "$ASSETS_DIR/m308-tweaks.zip"
echo ""

# --- Copy index.html to assets/webroot/ (for WebView) ---
echo "=== Copying webroot index.html ==="
mkdir -p "$ASSETS_DIR/webroot"
cp "$MODULE_DIR/webroot/index.html" "$ASSETS_DIR/webroot/index.html"
echo "Copied: $ASSETS_DIR/webroot/index.html"
echo ""

# --- Build ---
echo "=== Running build.sh ==="
bash "$BUILD_SCRIPT"
echo ""

# --- Install ---
if [ "$INSTALL" = true ]; then
    echo "=== Installing APK ==="
    adb -s 0123456789ABCDEF install -r "$PROJECT_DIR/out/tweaks.apk"
    echo "Install complete."
else
    echo "=== Skipping installation (--no-install) ==="
fi