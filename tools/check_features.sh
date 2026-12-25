#!/system/bin/sh
# Read-only check before pocket lock, battery info and the headphone action (run as root on the player).
# It turns the screen off and on by itself; nothing else changes.
echo "== keys and switches of the input devices"
getevent -lp 2>/dev/null | grep -E 'add device|name:|KEY |SW |KEY_|SW_'
echo "== battery"
ls /sys/class/power_supply
for f in /sys/class/power_supply/battery/*; do
    case "${f##*/}" in *urrent*|*olt*|*emp*|capacity|status|health|*harge_full*|*harge_counter*|*ycle*) echo "${f##*/}=$(cat "$f" 2>/dev/null)" ;; esac
done
echo "== screen"
for f in /sys/class/leds/lcd-backlight/brightness /sys/class/backlight/*/brightness; do
    [ -f "$f" ] && echo "on: $f=$(cat "$f")"
done
input keyevent 223; sleep 3
for f in /sys/class/leds/lcd-backlight/brightness /sys/class/backlight/*/brightness; do
    [ -f "$f" ] && echo "off: $f=$(cat "$f")"
done
input keyevent 224
echo "== poweramp"
pm list packages | grep -i maxmpz
echo ""
echo ">>> NOW: unplug the headphones, wait 3 seconds, plug them in again (you have 30 seconds)"
# no pipe here: getevent holds back its output in a pipe and timeout would lose it
timeout 30 getevent -lq
echo "== done"
