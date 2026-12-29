#!/system/bin/sh
# dac.sh start | status | set 0|1
# After a boot the firmware leaves GPIO13 (power of the headphone DAC) on until something was played through
# the headphones and they were stopped. The player then drains about 45 mA while asleep instead of a few.
# The fix switches the pin off once after boot, which is what that first playback does. On by default.
DATA=${M308_DATA:-/data/adb/m308_tweaks}
CONF=$DATA/dac.conf
GPIO=${M308_GPIO:-/sys/devices/virtual/misc/mtgpio/pin}
SND=${M308_SND:-/proc/asound/card0}
DELAY=${M308_DELAY:-60}
WL=${M308_WL:-/sys/power}

load() {
    ON=$(cat "$CONF" 2>/dev/null)
    [ "$ON" = 0 ] || ON=1
}
# a line of the pin file is " 13:abcdefgh", the fourth digit is the output level
pin() {
    l=$(grep '^ *13:[0-9][0-9][0-9][0-9]' "$GPIO" 2>/dev/null)
    case "$l" in *13:???1*) echo 1 ;; *13:???0*) echo 0 ;; *) echo na ;; esac
}
playing() { for f in "$SND"/pcm*p/sub*/status; do grep -q -v '^closed' "$f" 2>/dev/null && return 0; done; return 1; }
# while something plays the DAC is needed, and stopping it switches the pin off by itself
off() {
    playing && return 0
    if [ "$(pin)" = 1 ]; then echo "-wdout 13 0" > "$GPIO"; fi
}

case "$1" in
    start) setsid sh "$0" boot </dev/null >/dev/null 2>&1 & ;;
    boot)
        # sleep counts only the time the player is awake: without the wake lock the delay below stretched
        # to most of an hour in real use, and the DAC drained all that time (seen 2026-12-29)
        echo m308_dac > "$WL/wake_lock"
        n=0
        while [ "$(getprop sys.boot_completed)" != 1 ] && [ $n -lt 120 ]; do sleep 2; n=$((n+1)); done
        sleep $DELAY
        load
        if [ "$ON" = 1 ]; then off; fi
        mkdir -p "$DATA" && echo "$(date '+%m-%d %H:%M:%S') after boot: fix=$ON pin=$(pin)" > "$DATA/dac.log"
        echo m308_dac > "$WL/wake_unlock"
        ;;
    status)
        load
        echo "$ON $(pin)" ;;
    set)
        case "$2" in 0|1) ;; *) echo bad; exit 1 ;; esac
        mkdir -p "$DATA" && echo "$2" > "$CONF" || { echo bad; exit 1; }
        # switching the fix off takes effect at the next boot: the stock state is not restored by hand
        if [ "$2" = 1 ]; then off; fi
        echo ok ;;
esac
