#!/usr/bin/env bash
# find_vldo.sh: run on the computer, about 10 minutes. Reboots the player, then asks for one action
# at a time and notes after which one the regulator vldo28_1 changes (see docs/NOTES.md, night drain).
OUT=${1:-$HOME/Downloads/m308-find.txt}
A="adb -s 0123456789ABCDEF"
WAIT=${M308_WAIT:-8}
root() { $A shell -n "su -c '$1'" | tr -d '\r'; }
R='r=$(grep -lx vldo28_1 /sys/class/regulator/*/name); r=${r%/name}'
state() { root "$R; echo \$(cat \$r/state) users=\$(cat \$r/num_users)"; }

echo "Rebooting the player, keep the cable connected..."
root "rm -f /data/adb/service.d/m308-vldo.sh; svc power reboot"
sleep "$WAIT"
$A wait-for-device
until [ "$($A shell -n getprop sys.boot_completed | tr -d '\r')" = 1 ]; do sleep 3; done
sleep "$WAIT"
{
    echo "== users of vldo28_1"
    root "$R; ls \$r; grep -A6 vldo28_1 /sys/kernel/debug/regulator/regulator_summary | head -8"
    last=$(state)
    echo "after boot: $last"
} > "$OUT"
cat "$OUT" | tail -n 1

n=0
while IFS= read -r -u 3 step; do
    n=$((n+1))
    printf '\n%s. %s\n   Done? Press Enter ' "$n" "$step"
    read -r _
    sleep "$WAIT"
    now=$(state)
    mark=
    [ "$now" != "$last" ] && mark="   <-- CHANGED"
    echo "$n. $step: $now$mark" | tee -a "$OUT"
    if [ -n "$mark" ]; then
        { echo "== kernel log at the change"; root "dmesg | tail -n 300" | grep -v -E 'CLDMA|wakeup_source' | tail -n 60 | cut -c1-150; } >> "$OUT"
    fi
    last=$now
done 3<<'STEPS'
Turn the screen off with Power, wait 20 seconds, turn it on
Plug headphones in
Play music for 20 seconds, then pause
Unplug the headphones
Turn the volume wheel and press Up and Down
Turn Wi-Fi off, then on
Turn Bluetooth off, then on
Rotate the player, shake it, cover the top of the screen with a hand
Open Settings > Display and move the brightness slider
Insert or remove the SD card (skip if not possible)
STEPS
echo "Saved to $OUT"
