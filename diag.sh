#!/usr/bin/env bash
# diag.sh - Device diagnostic collector
# Creates diag/diag-YYYYMMDD-HHMM.txt with device information
set -euo pipefail

PROJECT_DIR="$(cd "$(dirname "$0")" && pwd)"
DIAG_DIR="$PROJECT_DIR/diag"
mkdir -p "$DIAG_DIR"

# Generate timestamp filename
TIMESTAMP=$(date +%Y%m%d-%H%M)
OUTPUT_FILE="$DIAG_DIR/diag-$TIMESTAMP.txt"

# Write header
echo "=== M308 Tweaks Diagnostic Report ===" > "$OUTPUT_FILE"
echo "Generated: $(date) " >> "$OUTPUT_FILE"
echo "" >> "$OUTPUT_FILE"

# Module version
echo "--- Module Information ---" >> "$OUTPUT_FILE"
if [ -f "$PROJECT_DIR/module/module.prop" ]; then
    echo "Module.prop:" >> "$OUTPUT_FILE"
    cat "$PROJECT_DIR/module/module.prop" >> "$OUTPUT_FILE"
else
    echo "module.prop: NOT FOUND" >> "$OUTPUT_FILE"
fi
echo "" >> "$OUTPUT_FILE"

# ui.state
echo "--- UI State ---" >> "$OUTPUT_FILE"
if [ -f "$PROJECT_DIR/module/ui.state" ]; then
    echo "ui.state: $(cat "$PROJECT_DIR/module/ui.state")" >> "$OUTPUT_FILE"
else
    echo "ui.state: NOT FOUND" >> "$OUTPUT_FILE"
fi
echo "" >> "$OUTPUT_FILE"

# ADB device info
echo "--- Device Information ---" >> "$OUTPUT_FILE"
if adb -s 0123456789ABCDEF devices 2>/dev/null | grep -q "0123456789ABCDEF"; then
    echo "Device: 0123456789ABCDEF" >> "$OUTPUT_FILE"
    adb -s 0123456789ABCDEF getvar device: >> "$OUTPUT_FILE"
    adb -s 0123456789ABCDEF getvar product: >> "$OUTPUT_FILE"
    adb -s 0123456789ABCDEF getvar build: >> "$OUTPUT_FILE"
else
    echo "Device: NOT FOUND" >> "$OUTPUT_FILE"
fi
echo "" >> "$OUTPUT_FILE"

# Tweaks status
echo "--- Tweaks Status ---" >> "$OUTPUT_FILE"
if [ -x "$PROJECT_DIR/module/tweaks.sh" ]; then
    echo "tweaks.sh status: $(bash "$PROJECT_DIR/module/tweaks.sh" status 2>/dev/null || echo "ERROR")" >> "$OUTPUT_FILE"
else
    echo "tweaks.sh: NOT FOUND" >> "$OUTPUT_FILE"
fi
echo "" >> "$OUTPUT_FILE"

# Power status
echo "--- Power Status ---" >> "$OUTPUT_FILE"
if [ -x "$PROJECT_DIR/module/power.sh" ]; then
    echo "power.sh status: $(bash "$PROJECT_DIR/module/power.sh" status 2>/dev/null || echo "ERROR")" >> "$OUTPUT_FILE"
else
    echo "power.sh: NOT FOUND" >> "$OUTPUT_FILE"
fi
echo "" >> "$OUTPUT_FILE"

# Charge status
echo "--- Charge Status ---" >> "$OUTPUT_FILE"
if [ -x "$PROJECT_DIR/module/charge.sh" ]; then
    echo "charge.sh status: $(bash "$PROJECT_DIR/module/charge.sh" status 2>/dev/null || echo "ERROR")" >> "$OUTPUT_FILE"
    if [ -f "$PROJECT_DIR/module/charge.conf" ]; then
        echo "charge.conf: $(cat "$PROJECT_DIR/module/charge.conf")" >> "$OUTPUT_FILE"
    else
        echo "charge.conf: NOT FOUND" >> "$OUTPUT_FILE"
    fi
else
    echo "charge.sh: NOT FOUND" >> "$OUTPUT_FILE"
fi
echo "" >> "$OUTPUT_FILE"

# CPU frequencies and governors
echo "--- CPU Information ---" >> "$OUTPUT_FILE"
for cpu in 0 1 2 3; do
    path="/sys/devices/system/cpu/cpu$cpu/cpufreq"
    if [ -d "$path" ]; then
        echo "CPU$cpu:" >> "$OUTPUT_FILE"
        if [ -f "$path/scaling_governor" ]; then
            echo "  governor: $(cat "$path/scaling_governor")" >> "$OUTPUT_FILE"
        fi
        if [ -f "$path/scaling_cur_freq" ]; then
            echo "  current: $(cat "$path/scaling_cur_freq") Hz" >> "$OUTPUT_FILE"
        fi
        if [ -f "$path/cpuinfo_max_freq" ]; then
            echo "  max: $(cat "$path/cpuinfo_max_freq") Hz" >> "$OUTPUT_FILE"
        fi
        if [ -f "$path/cpuinfo_min_freq" ]; then
            echo "  min: $(cat "$path/cpuinfo_min_freq") Hz" >> "$OUTPUT_FILE"
        fi
        echo "" >> "$OUTPUT_FILE"
    fi
done

# Battery info
echo "--- Battery Information ---" >> "$OUTPUT_FILE"
if [ -d "/sys/class/power_supply" ]; then
    for ps in /sys/class/power_supply/power_supply*; do
        if [ -f "$ps/status" ]; then
            echo "$(basename "$ps"): $(cat "$ps/status")" >> "$OUTPUT_FILE"
        fi
        if [ -f "$ps/capacity" ]; then
            echo "  capacity: $(cat "$ps/capacity")%" >> "$OUTPUT_FILE"
        fi
        if [ -f "$ps/voltage_now" ]; then
            echo "  voltage: $(cat "$ps/voltage_now") mV" >> "$OUTPUT_FILE"
        fi
    done
fi
echo "" >> "$OUTPUT_FILE"

# dmesg charging info
echo "--- Recent dmesg (charging) ---" >> "$OUTPUT_FILE"
if command -v dmesg >/dev/null; then
    dmesg | grep -i "charge\|battery\|mtk" | tail -30 >> "$OUTPUT_FILE"
fi
echo "" >> "$OUTPUT_FILE"

# File info
echo "--- Files ---" >> "$OUTPUT_FILE"
ls -la "$OUTPUT_FILE" >> "$OUTPUT_FILE"

echo "Diagnostic file written to: $OUTPUT_FILE"
