#!/system/bin/sh
# dac.sh start
# After a boot the firmware leaves GPIO13 (power of the headphone DAC) on until something was played through
# the headphones and they were stopped. The player then drains about 45 mA while asleep instead of 7.
# This switches the pin off once after boot, which is what that first playback does.
GPIO=${M308_GPIO:-/sys/devices/virtual/misc/mtgpio/pin}
SND=${M308_SND:-/proc/asound/card0}
DELAY=${M308_DELAY:-60}

# a line of the pin file is " 13:abcdefgh", the fourth digit is the output level
on() { grep -q '^ *13:[0-9][0-9][0-9]1' "$GPIO" 2>/dev/null; }
playing() { for f in "$SND"/pcm*p/sub*/status; do grep -q -v '^closed' "$f" 2>/dev/null && return 0; done; return 1; }

case "$1" in
    start) setsid sh "$0" boot </dev/null >/dev/null 2>&1 & ;;
    boot)
        n=0
        while [ "$(getprop sys.boot_completed)" != 1 ] && [ $n -lt 120 ]; do sleep 2; n=$((n+1)); done
        sleep $DELAY
        # while something plays the DAC is needed, and stopping it switches the pin off by itself
        playing && exit 0
        if on; then echo "-wdout 13 0" > "$GPIO"; fi
        ;;
esac
