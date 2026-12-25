#!/system/bin/sh
# Read-only: finds what differs between screen on and screen off (run as root on the player).
# It turns the screen off and on by itself.
snap() {
    for f in /sys/class/leds/*/brightness /sys/class/graphics/fb0/blank /sys/class/graphics/fb0/state \
             /sys/class/graphics/fb0/show_blank_event /sys/class/backlight/*/brightness /sys/class/backlight/*/bl_power; do
        [ -f "$f" ] && echo "$f=$(cat "$f" 2>/dev/null)"
    done
    getprop
    dumpsys power | grep -E 'mWakefulness=|Display Power'
}
D=/data/local/tmp
input keyevent 224; sleep 2
snap > $D/on.txt
input keyevent 223; sleep 6
snap > $D/off.txt
input keyevent 224
echo "== only with the screen on"; grep -vxF -f $D/off.txt $D/on.txt
echo "== only with the screen off"; grep -vxF -f $D/on.txt $D/off.txt
rm -f $D/on.txt $D/off.txt
